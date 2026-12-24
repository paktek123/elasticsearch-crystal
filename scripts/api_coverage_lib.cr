require "json"

# Diffing logic for the API coverage report. Pure functions, no network.
module ApiCoverage
  # `stack_visibility` is nil for endpoints not available on the stack (serverless-only).
  # `deprecation` is the version that deprecated the endpoint.
  record SpecEndpoint, namespace : String, name : String, query : Set(String), path : Set(String),
    stack_visibility : String?, stability : String, since : String?, deprecation : String? do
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

  record ClientEndpoint, namespace : String, name : String, params : Set(String), path : Set(String), file : String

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

  # Options the client consumes itself; they are never sent as query params.
  CLIENT_ONLY_OPTIONS = Set{"ignore", "request_timeout", "opaque_id"}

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
      if (req = ep["request"]?) && req.raw && (t = types["#{req["namespace"].as_s}.#{req["name"].as_s}"]?)
        collect_params(t, types, query, path, Set(String).new)
      end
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
        deprecation: ep["deprecation"]?.try(&.["version"]?).try(&.as_s))
    end
    result
  end

  # Collects query/path params of a request type plus everything it inherits (recursively)
  # and the properties of its attached behaviors (e.g. CommonQueryParameters, whose
  # properties are all query params). `seen` guards against cycles.
  private def self.collect_params(t : JSON::Any, types : Hash(String, JSON::Any), query : Set(String), path : Set(String), seen : Set(String)) : Nil
    n = t["name"]
    return unless seen.add?("#{n["namespace"].as_s}.#{n["name"].as_s}")
    t["query"]?.try &.as_a.each { |p| query << p["name"].as_s }
    t["path"]?.try &.as_a.each { |p| path << p["name"].as_s }
    t["attachedBehaviors"]?.try &.as_a.each do |b|
      # Behaviors are listed by bare name and live in the `_spec_utils` namespace.
      if (bt = types["_spec_utils.#{b.as_s}"]?) && seen.add?("_spec_utils.#{b.as_s}")
        bt["properties"]?.try &.as_a.each { |p| query << p["name"].as_s }
      end
    end
    if (parent = t["inherits"]?.try &.["type"]?) && (pt = types["#{parent["namespace"].as_s}.#{parent["name"].as_s}"]?)
      collect_params(pt, types, query, path, seen)
    end
  end

  # Extracts the client method, valid_params and path args from one action file.
  def self.parse_client_file(namespace : String, file : String, source : String) : ClientEndpoint?
    name = source.match(/^\s*def ([a-z][a-z0-9_]*[?!]?)\(/m).try &.[1]
    return nil unless name
    params = Set(String).new
    if (m = source.match(/valid_params\s*=\s*\[(.*?)\]/m))
      m[1].scan(/:([A-Za-z_][A-Za-z0-9_]*)/) { |s| params << s[1] }
    end
    path = Set(String).new
    source.scan(/arguments(?:\[:|\.delete\(:)([a-z_]+)/) { |s| path << s[1] }
    path -= params
    path.delete("body")
    ClientEndpoint.new(namespace, name.rstrip("?!"), params, path, file)
  end

  # Reads src/elasticsearch/api/actions/**.cr (top level = root namespace).
  def self.parse_client(actions_dir : String) : Array(ClientEndpoint)
    out = [] of ClientEndpoint
    Dir.glob(File.join(actions_dir, "**", "*.cr")).sort.each do |f|
      rel = f.sub(actions_dir, "").lstrip('/')
      ns = rel.includes?('/') ? rel.split('/').first : ROOT
      if ep = parse_client_file(ns, rel, File.read(f))
        out << ep
      end
    end
    out
  end

  # Spec names use e.g. "exists" for HEAD; the client may name things slightly differently, so match by namespace + method name.
  # `common` params count as implemented on every endpoint, but are only reported as
  # client-only when an action lists one in its own `valid_params`.
  def self.diff(spec : Hash(String, SpecEndpoint), client : Array(ClientEndpoint), common = Set(String).new) : Hash(String, NamespaceReport)
    reports = Hash(String, NamespaceReport).new { |h, k| h[k] = NamespaceReport.new }
    by_key = {} of String => ClientEndpoint
    client.each { |c| by_key["#{c.namespace}.#{c.name}"] = c }

    spec.each do |key, s|
      r = reports[s.namespace]
      if (c = by_key[key]?)
        r.implemented << s.name
        d = ParamDiff.new(s.name, (s.query - c.params - common).to_a.sort, (c.params - s.query - CLIENT_ONLY_OPTIONS).to_a.sort,
          (s.path - c.path).to_a.sort, (c.path - s.path).to_a.sort)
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
      reports[c.namespace].client_only << c.name unless spec.has_key?("#{c.namespace}.#{c.name}")
    end
    reports.each_value do |r|
      r.implemented.sort!
      r.missing.sort!
      r.client_only.sort!
      r.diffs.sort_by!(&.endpoint)
    end
    reports.to_a.sort_by(&.first).to_h
  end

  def self.markdown(reports : Hash(String, NamespaceReport), branch : String) : String
    String.build do |io|
      io << "# API coverage\n\n"
      io << "Generated by `make api-coverage` from `elastic/elasticsearch-specification` branch `#{branch}`. Do not edit by hand.\n\n"
      io << "Path-param detection for the client is heuristic (arguments read by each action); query params come from `valid_params`, plus the common params every action accepts (`COMMON_QUERY_PARAMS`).\n\n"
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
