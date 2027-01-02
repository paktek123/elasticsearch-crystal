require "json"

# Diffing logic for the API coverage report. Pure functions, no network.
module ApiCoverage
  # `stack_visibility` is nil for endpoints not available on the stack (serverless-only).
  # `deprecation` is the version that deprecated the endpoint. `hidden` params (serverless-only,
  # private or behind a feature flag) are in neither `query` nor `path`.
  record SpecEndpoint, namespace : String, name : String, query : Set(String), path : Set(String),
    stack_visibility : String?, stability : String, since : String?, deprecation : String?,
    hidden : Set(String) do
    # Why the endpoint is not counted as missing, or nil if stack users are meant to call it.
    def exclusion : String?
      case stack_visibility
      when nil            then "serverless-only"
      when "private"      then "private"
      when "feature_flag" then "feature flag"
      end
    end

    # Markers shown after the name in "Missing from client".
    def flags : String
      String.build do |io|
        io << " (experimental)" if stability == "experimental"
        io << " (deprecated)" if deprecation
      end
    end
  end

  # `taken` are the `params` the action also deletes from its arguments, so they may be path args.
  record ClientEndpoint, namespace : String, name : String, params : Set(String), path : Set(String), file : String,
    taken : Set(String)

  record ParamDiff, endpoint : String, spec_only_query : Array(String), client_only_query : Array(String),
    spec_only_path : Array(String), client_only_path : Array(String) do
    def empty? : Bool
      spec_only_query.empty? && client_only_query.empty? && spec_only_path.empty? && client_only_path.empty?
    end
  end

  class NamespaceReport
    getter implemented = [] of String
    getter missing = [] of String
    # How many of `missing` have stability "stable".
    property missing_stable = 0
    # Endpoint name => markers, for the `missing` endpoints.
    getter flags = {} of String => String
    # Endpoint name => reason, for unimplemented endpoints not counted as missing.
    getter excluded = {} of String => String
    getter client_only = [] of String
    getter diffs = [] of ParamDiff
  end

  ROOT = "_root"

  # Spec endpoints implemented by a client method of another name (in the same namespace),
  # used when there is no method of the endpoint's own name.
  RENAMED = {
    # The 9.6 name of what the specification's `main` branch calls `chat_completion`.
    "inference.non_streaming_chat_completion" => "chat_completion",
    # On `main`. The client has `chat_completion_streaming` as the second method of
    # chat_completion_unified.cr, which is scanned under the name of its first.
    "inference.chat_completion_streaming" => "chat_completion_unified",
  }

  # Options the client consumes itself; they are never sent as query params.
  CLIENT_ONLY_OPTIONS = Set{"ignore", "request_timeout", "opaque_id", "snappy"}

  # Reads COMMON_QUERY_PARAMS, accepted by every action, from the source of namespace/common.cr.
  def self.parse_common_query_params(source : String) : Set(String)
    list = source.match(/COMMON_QUERY_PARAMS\s*=\s*\[(.*?)\]/m).try &.[1]
    raise "COMMON_QUERY_PARAMS not found in the client source" unless list
    params = Set(String).new
    list.gsub(/#.*/, "").scan(/:([a-z_]+)/) { |s| params << s[1] }
    params - CLIENT_ONLY_OPTIONS
  end

  # Parses the spec's schema.json into endpoints keyed by "namespace.name".
  def self.parse_spec(json : String) : Hash(String, SpecEndpoint)
    schema = JSON.parse(json)
    types = {} of String => JSON::Any
    schema["types"].as_a.each do |t|
      n = t["name"]
      types["#{n["namespace"].as_s}.#{n["name"].as_s}"] = t
    end
    result = {} of String => SpecEndpoint
    schema["endpoints"].as_a.each do |ep|
      full = ep["name"].as_s
      ns, _, name = full.rpartition('.')
      ns = ROOT if ns.empty?
      query = Set(String).new
      path = Set(String).new
      hidden = Set(String).new
      if (req = ep["request"]?) && req.raw && (t = types["#{req["namespace"].as_s}.#{req["name"].as_s}"]?)
        collect_params(t, types, query, path, hidden, Set(String).new)
      end
      # The spec names the ID of each `inference.put_<service>` endpoint `<service>_inference_id`.
      if full.starts_with?("inference.put_")
        path = path.map(&.sub(/^[a-z0-9]+_inference_id$/, "inference_id")).to_set
      end
      # A name that is public in one place is not hidden.
      hidden = hidden - query - path
      # No availability information at all means generally available. Otherwise an endpoint
      # without a `stack` entry is not available there; visibility and stability are optional.
      availability = ep["availability"]?.try(&.as_h)
      stack = availability.try &.["stack"]?
      visibility = if availability.nil? || availability.empty?
                     "public"
                   elsif stack
                     stack["visibility"]?.try(&.as_s) || "public"
                   end
      result[full.includes?('.') ? full : "#{ROOT}.#{full}"] = SpecEndpoint.new(ns, name, query, path,
        stack_visibility: visibility,
        stability: stack.try(&.["stability"]?).try(&.as_s) || "stable",
        since: stack.try(&.["since"]?).try(&.as_s),
        deprecation: ep["deprecation"]?.try(&.["version"]?).try(&.as_s),
        hidden: hidden)
    end
    result
  end

  # Collects query/path params of a request type plus everything it inherits (recursively)
  # and the properties of its attached behaviors (e.g. CommonQueryParameters, whose
  # properties are all query params). `seen` guards against cycles.
  private def self.collect_params(t : JSON::Any, types : Hash(String, JSON::Any), query : Set(String), path : Set(String),
                                  hidden : Set(String), seen : Set(String)) : Nil
    n = t["name"]
    return unless seen.add?("#{n["namespace"].as_s}.#{n["name"].as_s}")
    t["query"]?.try &.as_a.each { |p| add_param(p, query, hidden) }
    t["path"]?.try &.as_a.each { |p| add_param(p, path, hidden) }
    t["attachedBehaviors"]?.try &.as_a.each do |b|
      # Behaviors are listed by bare name and live in the `_spec_utils` namespace.
      if (bt = types["_spec_utils.#{b.as_s}"]?) && seen.add?("_spec_utils.#{b.as_s}")
        bt["properties"]?.try &.as_a.each { |p| add_param(p, query, hidden) }
      end
    end
    if (parent = t["inherits"]?.try &.["type"]?) && (pt = types["#{parent["namespace"].as_s}.#{parent["name"].as_s}"]?)
      collect_params(pt, types, query, path, hidden, seen)
    end
  end

  # Adds a param to `names`, or to `hidden` when stack users are not meant to send it:
  # its availability has no `stack` entry, or one that is private or behind a feature flag.
  private def self.add_param(param : JSON::Any, names : Set(String), hidden : Set(String)) : Nil
    availability = param["availability"]?.try(&.as_h)
    if availability && !availability.empty?
      stack = availability["stack"]?
      visibility = stack.try(&.["visibility"]?).try(&.as_s)
      if stack.nil? || visibility == "private" || visibility == "feature_flag"
        hidden << param["name"].as_s
        return
      end
    end
    names << param["name"].as_s
  end

  # A literal array, which may hold quoted symbols such as `:"match[]"`.
  LIST = %q(\[((?:"[^"]*"|[^\]"])*)\])

  # The params list (inline, or a variable) and optional exclude list of one
  # `__validate_and_extract_params` call.
  EXTRACT_CALL = Regex.new(
    "__validate_and_extract_params[ (]\\s*[a-z_]+(?:\\.[a-z_]+(?:\\([^)]*\\))?)?\\s*," \
    "\\s*(?:#{LIST}|[a-z_]+)(?:\\s*,\\s*#{LIST})?", Regex::Options::MULTILINE)

  # Path args read by helpers that are not private methods, so the scanner cannot follow them.
  HELPER_PATH_ARGS = {"Prometheus.path(" => ["index"]}

  private def self.symbols(list : String) : Array(String)
    list.gsub(/#[^{\n][^\n]*/, "").scan(/:(?:"([^"]+)"|([A-Za-z_][A-Za-z0-9_]*))/).map { |s| s[1]? || s[2] }
  end

  # The private methods of a source file, keyed by name.
  def self.parse_helpers(source : String) : Hash(String, String)
    helpers = {} of String => String
    source.scan(/^([ \t]*)private def ([a-z_][a-z0-9_]*[?!]?).*?^\1end$/m) { |m| helpers[m[2]] = m[0] }
    helpers
  end

  # `source` without its private methods, followed by those it calls, directly or not.
  private def self.with_helpers(source : String, helpers : Hash(String, String)) : String
    all = helpers.merge(parse_helpers(source))
    code = all.each_value.reduce(source) { |text, body| text.sub(body, "") }
    pending = all.dup
    loop do
      name = pending.keys.find { |n| code.matches?(Regex.new("(?<![\\w.:])#{Regex.escape(n)}\\(")) }
      return code unless name
      code += "\n" + pending.delete(name).not_nil!
    end
  end

  # One source per method that a `{% for x in CONSTANT %}` loop generates, where the
  # constant is a `%w(...)` list; otherwise the source itself.
  private def self.expand_macro_loops(source : String) : Array(String)
    loop_match = source.match(/\{% for ([a-z_]+) in ([A-Z_]+) %\}(.*?)\{% end %\}/m)
    return [source] unless loop_match
    values = source.match(Regex.new("#{loop_match[2]}\\s*=\\s*%w\\(([^)]*)\\)")).try &.[1]
    return [source] unless values
    values.split.map { |v| loop_match[3].gsub("{{#{loop_match[1]}.id}}", v) }
  end

  # The first client method of an action file, or nil if it defines none.
  def self.parse_client_file(namespace : String, file : String, source : String) : ClientEndpoint?
    parse_client_endpoints(namespace, file, source).first?
  end

  # Extracts the client methods of one action file, with their query params and path args.
  # `helpers` are private methods defined elsewhere in the namespace.
  def self.parse_client_endpoints(namespace : String, file : String, source : String,
                                  helpers = {} of String => String) : Array(ClientEndpoint)
    expand_macro_loops(source).compact_map do |method_source|
      parse_client_method(namespace, file, with_helpers(method_source, helpers))
    end
  end

  private def self.parse_client_method(namespace : String, file : String, source : String) : ClientEndpoint?
    name = source.match(/^\s*def ([a-z][a-z0-9_]*[?!]?)\(/m).try &.[1]
    return nil unless name
    params = Set(String).new
    excluded = Set(String).new
    source.scan(Regex.new("valid_params\\s*=\\s*#{LIST}", Regex::Options::MULTILINE)) { |m| params.concat(symbols(m[1])) }
    source.scan(EXTRACT_CALL) do |m|
      m[1]?.try { |list| params.concat(symbols(list)) }
      m[2]?.try { |list| excluded.concat(symbols(list)) }
    end
    params -= excluded
    path, deleted = path_args(source)
    taken = params & deleted
    path -= params
    path.delete("body")
    path -= CLIENT_ONLY_OPTIONS
    ClientEndpoint.new(namespace, name.rstrip("?!"), params, path, file, taken)
  end

  # A literal tuple or array of symbols that a block walks, with the block argument's name.
  NAME_LOOP = /[{\[]((?:\s*:[a-z_]+\s*,?)+)[}\]]\.(?:each|map)\s*(?:do|\{)\s*\|([a-z_]+)\|/

  # The `Utils` methods that turn a value into part of a path.
  PATH_ENCODER = "Utils\\.__(?:path_segment|encode_segment|encode_segment_list|encode_name_list|" \
                 "name_list|required_name_list|required_path_list|escape|listify)\\(\\s*"

  # The path args a method reads, and those among them it deletes. They may be read from
  # `arguments` or a copy of it, one at a time or through a loop of names. A loop counts only
  # when it encodes what it reads for the path, as others move options into the body.
  private def self.path_args(source : String) : {Set(String), Set(String)}
    copies = source.scan(/\b([a-z_]+) = arguments\.(?:dup|clone)\b/).map(&.[1])
    hashes = "(?<![\\w.])(?:#{(["arguments"] + copies).uniq.join('|')})"
    path = Set(String).new
    deleted = Set(String).new
    source.scan(Regex.new("#{hashes}(\\[|\\.delete\\():([a-z_]+)")) do |s|
      path << s[2]
      deleted << s[2] if s[1] != "["
    end
    source.scan(NAME_LOOP) do |loop_match|
      reads = source.scan(Regex.new("#{PATH_ENCODER}#{hashes}(\\[|\\.delete\\()#{loop_match[2]}\\b"))
      next if reads.empty?
      names = symbols(loop_match[1])
      path.concat(names)
      deleted.concat(names) if reads.any? { |r| r[1] != "[" }
    end
    source.scan(/arguments\.reject\(([^)]*)\)/) { |s| path.concat(symbols(s[1])) }
    source.scan(/\(arguments,\s*:([a-z_]+)\)/) { |s| path << s[1] }
    HELPER_PATH_ARGS.each { |call, args| path.concat(args) if source.includes?(call) }
    {path, deleted}
  end

  # Reads src/elasticsearch/api/actions/**.cr (top level = root namespace). Private
  # methods are shared within a namespace, including those in ../namespace/<name>.cr.
  def self.parse_client(actions_dir : String) : Array(ClientEndpoint)
    files = Dir.glob(File.join(actions_dir, "**", "*.cr")).sort.map do |f|
      rel = f.sub(actions_dir, "").lstrip('/')
      ns = rel.includes?('/') ? rel.split('/').first : ROOT
      {ns, rel, File.read(f)}
    end
    files.group_by(&.[0]).flat_map do |ns, group|
      helpers = {} of String => String
      shared = File.join(actions_dir, "..", "namespace", "#{ns}.cr")
      helpers.merge!(parse_helpers(File.read(shared))) if File.exists?(shared)
      group.each { |(_, _, source)| helpers.merge!(parse_helpers(source)) }
      group.flat_map { |(_, rel, source)| parse_client_endpoints(ns, rel, source, helpers) }
    end
  end

  # Spec names use e.g. "exists" for HEAD; the client may name things slightly differently, so match by namespace + method name.
  # `common` params count as implemented on every endpoint, but are only reported as
  # client-only when an action lists one in its own `valid_params`.
  def self.diff(spec : Hash(String, SpecEndpoint), client : Array(ClientEndpoint), common = Set(String).new) : Hash(String, NamespaceReport)
    reports = Hash(String, NamespaceReport).new { |h, k| h[k] = NamespaceReport.new }
    by_key = {} of String => ClientEndpoint
    client.each { |c| by_key["#{c.namespace}.#{c.name}"] = c }
    renamed = Set(String).new

    spec.each do |key, s|
      r = reports[s.namespace]
      c = by_key[key]?
      if !c && (name = RENAMED[key]?) && (c = by_key["#{s.namespace}.#{name}"]?)
        renamed << "#{s.namespace}.#{name}"
      end
      if c
        r.implemented << s.name
        d = param_diff(s, c, common)
        r.diffs << d unless d.empty?
      elsif reason = s.exclusion
        r.excluded[s.name] = reason
      else
        r.missing << s.name
        r.flags[s.name] = s.flags
        r.missing_stable += 1 if s.stability == "stable"
      end
    end
    client.each do |c|
      key = "#{c.namespace}.#{c.name}"
      reports[c.namespace].client_only << c.name unless spec.has_key?(key) || renamed.includes?(key)
    end
    reports.each_value do |r|
      r.implemented.sort!
      r.missing.sort!
      r.client_only.sort!
      r.diffs.sort_by!(&.endpoint)
    end
    reports.to_a.sort_by(&.first).to_h
  end

  private def self.param_diff(s : SpecEndpoint, c : ClientEndpoint, common : Set(String)) : ParamDiff
    # A listed param that is deleted and is a path part in the spec is a path arg.
    taken = c.taken & s.path
    params = c.params - (taken - s.query)
    path = c.path | taken
    # A param the spec lists as both may be handled in either place.
    both = s.query & s.path
    ParamDiff.new(s.name, (s.query - params - common - (both & path)).to_a.sort,
      (params - s.query - s.hidden - CLIENT_ONLY_OPTIONS).to_a.sort,
      (s.path - path - (both & params)).to_a.sort,
      (path - s.path - s.hidden).to_a.sort)
  end

  def self.markdown(reports : Hash(String, NamespaceReport), branch : String) : String
    String.build do |io|
      io << "# API coverage\n\n"
      io << "Generated by `make api-coverage` from `elastic/elasticsearch-specification` branch `#{branch}`. Do not edit by hand.\n\n"
      io << "Path-param detection for the client is heuristic (arguments read by each action); query params come from the list each action passes to `__validate_and_extract_params`, minus the excluded keys, plus the common params every action accepts (`COMMON_QUERY_PARAMS`).\n\n"
      io << "Params that are behind a feature flag, private or serverless-only are left out. A param the spec lists as both path and query counts as implemented in either place.\n\n"
      io << "| Namespace | Implemented | Missing | Missing (stable) | Client-only (not in spec) | Endpoints with param differences |\n|---|---|---|---|---|---|\n"
      reports.each { |ns, r| io << "| #{ns} | #{r.implemented.size} | #{r.missing.size} | #{r.missing_stable} | #{r.client_only.size} | #{r.diffs.size} |\n" }
      reports.each do |ns, r|
        io << "\n## #{ns}\n"
        list(io, "Missing from client", r.missing, r.flags)
        list(io, "In client but not in spec", r.client_only)
        unless r.diffs.empty?
          io << "\n### Param differences\n\n| Endpoint | Query in spec, not in client | Query in client, not in spec | Path in spec, not in client | Path in client, not in spec |\n|---|---|---|---|---|\n"
          r.diffs.each do |d|
            io << "| #{d.endpoint} | #{cell(d.spec_only_query)} | #{cell(d.client_only_query)} | #{cell(d.spec_only_path)} | #{cell(d.client_only_path)} |\n"
          end
        end
      end
      excluded_section(io, reports)
    end
  end

  private def self.excluded_section(io, reports : Hash(String, NamespaceReport)) : Nil
    return if reports.each_value.all?(&.excluded.empty?)
    io << "\n## Excluded (private / serverless-only)\n\n"
    io << "Not implemented and not counted as missing: endpoints unavailable on the stack, private or behind a feature flag.\n\n"
    reports.each do |ns, r|
      next if r.excluded.empty?
      io << "- #{ns}: " << r.excluded.keys.sort!.map { |n| "`#{n}` (#{r.excluded[n]})" }.join(", ") << "\n"
    end
  end

  private def self.cell(a : Array(String)) : String
    a.map { |x| "`#{x}`" }.join(", ")
  end

  private def self.list(io, title, items, flags = {} of String => String)
    return if items.empty?
    io << "\n### #{title} (#{items.size})\n\n" << items.map { |i| "`#{i}`#{flags[i]?}" }.join(", ") << "\n"
  end
end
