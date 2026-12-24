# Dev tool: compares this client with the Elasticsearch REST API spec and writes API_COVERAGE.md.
#
#   crystal run scripts/api_coverage.cr -- [--branch 9.6|9.5|8.19] [--schema path/to/schema.json] [--out API_COVERAGE.md]
#
# Needs network access unless --schema is given. Not part of the spec suite.
require "http/client"
require "option_parser"
require "./api_coverage_lib"

branch = "9.6"
schema_path = nil.as(String?)
out_file = "API_COVERAGE.md"
OptionParser.parse do |p|
  p.banner = "Usage: api_coverage [options]"
  p.on("--branch NAME", "elasticsearch-specification branch (default 9.6; e.g. 9.5, 8.19)") { |v| branch = v }
  p.on("--schema FILE", "use a local schema.json instead of downloading") { |v| schema_path = v }
  p.on("--out FILE", "output file (default API_COVERAGE.md)") { |v| out_file = v }
end

json = if path = schema_path
         File.read(path)
       else
         url = "https://raw.githubusercontent.com/elastic/elasticsearch-specification/#{branch}/output/schema/schema.json"
         STDERR.puts "Downloading #{url}"
         res = HTTP::Client.get(url)
         abort "Download failed: HTTP #{res.status_code}" unless res.success?
         res.body
       end

root = File.expand_path("..", __DIR__)
spec = ApiCoverage.parse_spec(json)
client = ApiCoverage.parse_client(File.join(root, "src/elasticsearch/api/actions"))
common = ApiCoverage.parse_common_query_params(File.read(File.join(root, "src/elasticsearch/api/namespace/common.cr")))
File.write(out_file, ApiCoverage.markdown(ApiCoverage.diff(spec, client, common), branch))
STDERR.puts "Wrote #{out_file} (#{spec.size} spec endpoints, #{client.size} client endpoints)"
