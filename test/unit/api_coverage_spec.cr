require "spec"
require "../../scripts/api_coverage_lib"

SCHEMA = <<-JSON
{"endpoints":[
 {"name":"search","request":{"namespace":"_global.search","name":"Request"}},
 {"name":"info","request":{"namespace":"_global.info","name":"Request"}},
 {"name":"cat.health","request":{"namespace":"cat.health","name":"Request"}},
 {"name":"indices.get","request":{"namespace":"indices.get","name":"Request"}}
],
"types":[
 {"name":{"namespace":"_global.search","name":"Request"},"query":[{"name":"q"},{"name":"size"}],"path":[{"name":"index"}]},
 {"name":{"namespace":"_global.info","name":"Request"},"query":[],"path":[]},
 {"name":{"namespace":"cat.health","name":"Request"},"query":[{"name":"h"}],"path":[]},
 {"name":{"namespace":"indices.get","name":"Request"},"query":[],"path":[{"name":"index"}]}
]}
JSON

SEARCH_SRC = <<-CR
def search(arguments={} of Symbol => String)
  arguments[:index] = "_all" if !(arguments.has_key?(:index))
  valid_params = [
    :q,
    :explain ]
  path = Utils.__pathify arguments[:index].as(String), "_search"
end
CR

INHERIT_SCHEMA = <<-JSON
{"endpoints":[{"name":"cat.thing","request":{"namespace":"cat.thing","name":"Request"}}],
"types":[
 {"name":{"namespace":"cat.thing","name":"Request"},"inherits":{"type":{"name":"CatBase","namespace":"cat._types"}},"query":[{"name":"own"}],"path":[]},
 {"name":{"namespace":"cat._types","name":"CatBase"},"inherits":{"type":{"name":"Loop","namespace":"cat._types"}},"attachedBehaviors":["CommonQueryParameters"],"query":[{"name":"from_base"}]},
 {"name":{"namespace":"cat._types","name":"Loop"},"inherits":{"type":{"name":"CatBase","namespace":"cat._types"}},"query":[{"name":"from_loop"}]},
 {"name":{"namespace":"_spec_utils","name":"CommonQueryParameters"},"properties":[{"name":"human"},{"name":"pretty"}]}
]}
JSON

AVAILABILITY_SCHEMA = <<-JSON
{"endpoints":[
 {"name":"a.stable","availability":{"stack":{"stability":"stable","since":"8.1.0"},"serverless":{"visibility":"private"}}},
 {"name":"a.beta","availability":{"stack":{"stability":"beta","visibility":"public"}}},
 {"name":"a.experimental","availability":{"stack":{"stability":"experimental"}}},
 {"name":"a.deprecated","availability":{"stack":{}},"deprecation":{"version":"8.11.0","description":""}},
 {"name":"a.private","availability":{"stack":{"visibility":"private"}}},
 {"name":"a.flagged","availability":{"stack":{"visibility":"feature_flag","stability":"experimental"}}},
 {"name":"b.serverless","availability":{"serverless":{"stability":"experimental","visibility":"public"}}}
],
"types":[]}
JSON

describe ApiCoverage do
  availability = ApiCoverage.parse_spec(AVAILABILITY_SCHEMA)

  it "parses stack visibility, stability, since and deprecation" do
    s = availability["a.stable"]
    {s.stack_visibility, s.stability, s.since, s.deprecation}.should eq({"public", "stable", "8.1.0", nil})
    d = availability["a.deprecated"]
    {d.stability, d.since, d.deprecation}.should eq({"stable", nil, "8.11.0"})
    availability["a.private"].stack_visibility.should eq("private")
    availability["b.serverless"].stack_visibility.should be_nil
  end

  it "excludes private, feature-flagged and serverless-only endpoints from missing" do
    r = ApiCoverage.diff(availability, [] of ApiCoverage::ClientEndpoint)
    r["a"].missing.should eq(["beta", "deprecated", "experimental", "stable"])
    r["a"].missing_stable.should eq(2)
    r["a"].excluded.should eq({"private" => "private", "flagged" => "feature flag"})
    r["b"].missing.should be_empty
    r["b"].excluded.should eq({"serverless" => "serverless-only"})
  end

  it "marks missing endpoints and lists excluded ones at the end of the report" do
    report = ApiCoverage.markdown(ApiCoverage.diff(availability, [] of ApiCoverage::ClientEndpoint), "9.6")
    report.should contain("| Namespace | Implemented | Missing | Missing (stable) |")
    report.should contain("| a | 0 | 4 | 2 | 0 | 0 |")
    report.should contain("| b | 0 | 0 | 0 | 0 | 0 |")
    report.should contain("`beta`, `deprecated` (deprecated), `experimental` (experimental), `stable`\n")
    report.should end_with("- a: `flagged` (feature flag), `private` (private)\n- b: `serverless` (serverless-only)\n")
    report.should contain("\n## Excluded (private / serverless-only)\n")
  end

  it "counts an implemented private endpoint as implemented, not excluded" do
    client = [ApiCoverage.parse_client_file("a", "private.cr", "def private(arguments)\nend").not_nil!]
    r = ApiCoverage.diff(availability, client)["a"]
    r.implemented.should eq(["private"])
    r.excluded.keys.should eq(["flagged"])
  end

  it "includes inherited and behavior query params, tolerating cycles" do
    ApiCoverage.parse_spec(INHERIT_SCHEMA)["cat.thing"].query.should eq(Set{"own", "from_base", "from_loop", "human", "pretty"})
  end

  spec = ApiCoverage.parse_spec(SCHEMA)

  it "parses spec endpoints with query and path params" do
    spec["_root.search"].query.should eq(Set{"q", "size"})
    spec["_root.search"].path.should eq(Set{"index"})
    spec["cat.health"].namespace.should eq("cat")
  end

  it "parses a client action file" do
    c = ApiCoverage.parse_client_file("_root", "search.cr", SEARCH_SRC).not_nil!
    c.name.should eq("search")
    c.params.should eq(Set{"q", "explain"})
    c.path.should eq(Set{"index"})
  end

  it "reports implemented, missing, client-only and param differences" do
    client = [
      ApiCoverage.parse_client_file("_root", "search.cr", SEARCH_SRC).not_nil!,
      ApiCoverage.parse_client_file("cat", "health.cr", "def health(arguments={} of Symbol => String)\n valid_params = [:h]\nend").not_nil!,
      ApiCoverage.parse_client_file("cat", "old.cr", "def old_thing(arguments={} of Symbol => String)\nend").not_nil!,
    ]
    r = ApiCoverage.diff(spec, client)
    r["_root"].implemented.should eq(["search"])
    r["_root"].missing.should eq(["info"])
    r["indices"].missing.should eq(["get"])
    r["cat"].client_only.should eq(["old_thing"])
    r["cat"].diffs.should be_empty
    d = r["_root"].diffs.first
    d.spec_only_query.should eq(["size"])
    d.client_only_query.should eq(["explain"])
    ApiCoverage.markdown(r, "9.5").should contain("| _root | 1 | 1 | 1 | 0 | 1 |")
  end

  it "reads the common query params from the client source, without client-only options" do
    source = File.read(File.join(__DIR__, "../../src/elasticsearch/api/namespace/common.cr"))
    ApiCoverage.parse_common_query_params(source).should eq(Set{"format", "pretty", "human", "filter_path", "error_trace"})
  end

  it "does not report common params as missing from the client" do
    schema = ApiCoverage.parse_spec(INHERIT_SCHEMA)
    client = [ApiCoverage.parse_client_file("cat", "thing.cr", "def thing(arguments)\n valid_params = [:own, :from_base, :from_loop]\nend").not_nil!]
    ApiCoverage.diff(schema, client)["cat"].diffs.first.spec_only_query.should eq(["human", "pretty"])
    ApiCoverage.diff(schema, client, Set{"human", "pretty"})["cat"].diffs.should be_empty
  end

  it "does not report unlisted common params or client-only options as client-only" do
    src = "def search(arguments)\n valid_params = [:q, :size, :human, :ignore, :request_timeout, :opaque_id]\nend"
    client = [ApiCoverage.parse_client_file("_root", "search.cr", src).not_nil!]
    d = ApiCoverage.diff(spec, client, Set{"human", "pretty"})["_root"].diffs.first
    # `pretty` is not listed by the action; `human` is, so it is still reported.
    d.client_only_query.should eq(["human"])
  end

  # Namespace names from the summary table rows of a rendered report.
  summary_namespaces = ->(report : String) do
    report.lines.select(&.starts_with?("| ")).compact_map { |l| l.split('|')[1]?.try(&.strip) }
      .reject { |n| n == "Namespace" || n == "Endpoint" || n.empty? }
  end

  it "lists each namespace once in the rendered summary table" do
    r = ApiCoverage.diff(spec, [] of ApiCoverage::ClientEndpoint)
    names = summary_namespaces.call(ApiCoverage.markdown(r, "9.6"))
    names.sort.should eq(["_root", "cat", "indices"])
  end

  it "has no duplicated namespace in the summary table of the checked-in API_COVERAGE.md" do
    report = File.read(File.join(__DIR__, "../../API_COVERAGE.md"))
    # The summary table ends at the first "## <namespace>" heading.
    summary = report.split(/^## /m, 2).first
    names = summary_namespaces.call(summary)
    names.should_not be_empty
    names.tally.select { |_, c| c > 1 }.keys.should eq([] of String)
  end
end
