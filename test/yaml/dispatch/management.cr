# The enrich, ILM, ingest, Logstash, query rules, synonyms and tasks APIs of the
# dispatch table, and the calls their tests set up with.
module Elasticsearch::YamlRunner
  module Dispatch
    MANAGEMENT = {
      "enrich.delete_policy"               => Handler.new { |client, args| response(client.enrich.delete_policy(arguments(args))) },
      "enrich.execute_policy"              => Handler.new { |client, args| response(client.enrich.execute_policy(arguments(args))) },
      "enrich.get_policy"                  => Handler.new { |client, args| response(client.enrich.get_policy(arguments(args))) },
      "enrich.put_policy"                  => Handler.new { |client, args| response(client.enrich.put_policy(arguments(args))) },
      "enrich.stats"                       => Handler.new { |client, args| response(client.enrich.stats(arguments(args))) },
      "ilm.delete_lifecycle"               => Handler.new { |client, args| response(client.ilm.delete_lifecycle(arguments(args))) },
      "ilm.explain_lifecycle"              => Handler.new { |client, args| response(client.ilm.explain_lifecycle(arguments(args))) },
      "ilm.get_lifecycle"                  => Handler.new { |client, args| response(client.ilm.get_lifecycle(arguments(args))) },
      "ilm.get_status"                     => Handler.new { |client, args| response(client.ilm.get_status(arguments(args))) },
      "ilm.put_lifecycle"                  => Handler.new { |client, args| response(client.ilm.put_lifecycle(json_body_arguments(args))) },
      "ilm.remove_policy"                  => Handler.new { |client, args| response(client.ilm.remove_policy(arguments(args))) },
      "ilm.start"                          => Handler.new { |client, args| response(client.ilm.start(arguments(args))) },
      "ilm.stop"                           => Handler.new { |client, args| response(client.ilm.stop(arguments(args))) },
      "indices.create_data_stream"         => Handler.new { |client, args| response(client.indices.create_data_stream(arguments(args))) },
      "indices.delete_data_stream"         => Handler.new { |client, args| response(client.indices.delete_data_stream(arguments(args))) },
      "indices.put_index_template"         => Handler.new { |client, args| response(client.indices.put_index_template(arguments(args))) },
      "indices.reload_search_analyzers"    => Handler.new { |client, args| response(client.indices.reload_search_analyzers(arguments(args))) },
      "ingest.delete_geoip_database"       => Handler.new { |client, args| response(client.ingest.delete_geoip_database(arguments(args))) },
      "ingest.delete_ip_location_database" => Handler.new { |client, args| response(client.ingest.delete_ip_location_database(arguments(args))) },
      "ingest.delete_pipeline"             => Handler.new { |client, args| response(client.ingest.delete_pipeline(arguments(args))) },
      "ingest.geo_ip_stats"                => Handler.new { |client, args| response(client.ingest.geo_ip_stats(arguments(args))) },
      "ingest.get_geoip_database"          => Handler.new { |client, args| response(client.ingest.get_geoip_database(arguments(args))) },
      "ingest.get_ip_location_database"    => Handler.new { |client, args| response(client.ingest.get_ip_location_database(arguments(args))) },
      "ingest.get_pipeline"                => Handler.new { |client, args| response(client.ingest.get_pipeline(arguments(args))) },
      "ingest.processor_grok"              => Handler.new { |client, args| response(client.ingest.processor_grok(arguments(args))) },
      "ingest.put_geoip_database"          => Handler.new { |client, args| response(client.ingest.put_geoip_database(json_body_arguments(args))) },
      "ingest.put_ip_location_database"    => Handler.new { |client, args| response(client.ingest.put_ip_location_database(json_body_arguments(args))) },
      "ingest.put_pipeline"                => Handler.new { |client, args| response(client.ingest.put_pipeline(arguments(args))) },
      "ingest.simulate"                    => Handler.new { |client, args| response(client.ingest.simulate(arguments(args))) },
      "logstash.delete_pipeline"           => Handler.new { |client, args| response(client.logstash.delete_pipeline(arguments(args))) },
      "logstash.get_pipeline"              => Handler.new { |client, args| response(client.logstash.get_pipeline(arguments(args))) },
      "logstash.put_pipeline"              => Handler.new { |client, args| response(client.logstash.put_pipeline(arguments(args))) },
      "query_rules.delete_rule"            => Handler.new { |client, args| response(client.query_rules.delete_rule(arguments(args))) },
      "query_rules.delete_ruleset"         => Handler.new { |client, args| response(client.query_rules.delete_ruleset(arguments(args))) },
      "query_rules.get_rule"               => Handler.new { |client, args| response(client.query_rules.get_rule(arguments(args))) },
      "query_rules.get_ruleset"            => Handler.new { |client, args| response(client.query_rules.get_ruleset(arguments(args))) },
      "query_rules.list_rulesets"          => Handler.new { |client, args| response(client.query_rules.list_rulesets(arguments(args))) },
      "query_rules.put_rule"               => Handler.new { |client, args| response(client.query_rules.put_rule(arguments(args))) },
      "query_rules.put_ruleset"            => Handler.new { |client, args| response(client.query_rules.put_ruleset(arguments(args))) },
      "query_rules.test"                   => Handler.new { |client, args| response(client.query_rules.test(arguments(args))) },
      "synonyms.delete_synonym"            => Handler.new { |client, args| response(client.synonyms.delete_synonym(arguments(args))) },
      "synonyms.delete_synonym_rule"       => Handler.new { |client, args| response(client.synonyms.delete_synonym_rule(arguments(args))) },
      "synonyms.get_synonym"               => Handler.new { |client, args| response(client.synonyms.get_synonym(arguments(args))) },
      "synonyms.get_synonym_rule"          => Handler.new { |client, args| response(client.synonyms.get_synonym_rule(arguments(args))) },
      "synonyms.get_synonyms_sets"         => Handler.new { |client, args| response(client.synonyms.get_synonyms_sets(arguments(args))) },
      "synonyms.put_synonym"               => Handler.new { |client, args| response(client.synonyms.put_synonym(arguments(args))) },
      "synonyms.put_synonym_rule"          => Handler.new { |client, args| response(client.synonyms.put_synonym_rule(arguments(args))) },
      "tasks.cancel"                       => Handler.new { |client, args| response(client.tasks.cancel(arguments(args))) },
      "tasks.get"                          => Handler.new { |client, args| response(client.tasks.get(arguments(args))) },
      "tasks.list"                         => Handler.new { |client, args| response(client.tasks.list(arguments(args))) },
    }

    # Some tests give the body as a JSON string, which the client would encode again.
    private def self.json_body_arguments(args : Args) : Hash(Symbol, Value)
      result = arguments(args)
      if (body = result[:body]?).is_a?(String)
        result[:body] = JSON.parse(body).as_h
      end
      result
    end
  end
end
