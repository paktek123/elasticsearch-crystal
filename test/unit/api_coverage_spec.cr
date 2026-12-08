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

describe ApiCoverage do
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
    ApiCoverage.markdown(r, "9.5").should contain("| _root | 1 | 1 | 0 | 1 |")
  end
end
