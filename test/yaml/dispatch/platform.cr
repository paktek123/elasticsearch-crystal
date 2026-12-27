# Snapshot, transform, license, migration and other smaller namespaces of the dispatch table.
module Elasticsearch::YamlRunner
  module Dispatch
    PLATFORM = {
      "dangling_indices.list_dangling_indices" => Handler.new { |client, args| response(client.dangling_indices.list_dangling_indices(platform_arguments(args))) },
      "features.get_features"                  => Handler.new { |client, args| response(client.features.get_features(platform_arguments(args))) },
      "features.reset_features"                => Handler.new { |client, args| response(client.features.reset_features(platform_arguments(args))) },
      "graph.explore"                          => Handler.new { |client, args| response(client.graph.explore(platform_arguments(args))) },
      "health_report"                          => Handler.new { |client, args| response(client.health_report(platform_arguments(args))) },
      "indices.cancel_migrate_reindex"         => Handler.new { |client, args| response(client.indices.cancel_migrate_reindex(platform_arguments(args))) },
      "indices.close"                          => Handler.new { |client, args| response(client.indices.close(platform_arguments(args))) },
      "indices.create_data_stream"             => Handler.new { |client, args| response(client.indices.create_data_stream(platform_arguments(args))) },
      "indices.create_from"                    => Handler.new { |client, args| response(client.indices.create_from(platform_arguments(args))) },
      "indices.delete_data_stream"             => Handler.new { |client, args| response(client.indices.delete_data_stream(platform_arguments(args))) },
      "indices.delete_index_template"          => Handler.new { |client, args| response(client.indices.delete_index_template(platform_arguments(args))) },
      "indices.get_field_mapping"              => Handler.new { |client, args| response(client.indices.get_field_mapping(platform_arguments(args))) },
      "indices.get_mapping"                    => Handler.new { |client, args| response(client.indices.get_mapping(platform_arguments(args))) },
      "indices.get_migrate_reindex_status"     => Handler.new { |client, args| response(client.indices.get_migrate_reindex_status(platform_arguments(args))) },
      "indices.get_settings"                   => Handler.new { |client, args| response(client.indices.get_settings(platform_arguments(args))) },
      "indices.migrate_reindex"                => Handler.new { |client, args| response(client.indices.migrate_reindex(platform_arguments(args))) },
      "indices.put_index_template"             => Handler.new { |client, args| response(client.indices.put_index_template(platform_arguments(args))) },
      "indices.recovery"                       => Handler.new { |client, args| response(client.indices.recovery(platform_arguments(args))) },
      "license.delete"                         => Handler.new { |client, args| response(client.license.delete(platform_arguments(args))) },
      "license.get"                            => Handler.new { |client, args| response(client.license.get(platform_arguments(args))) },
      "license.get_basic_status"               => Handler.new { |client, args| response(client.license.get_basic_status(platform_arguments(args))) },
      "license.get_trial_status"               => Handler.new { |client, args| response(client.license.get_trial_status(platform_arguments(args))) },
      "license.post"                           => Handler.new { |client, args| response(client.license.post(platform_arguments(args))) },
      "license.post_start_basic"               => Handler.new { |client, args| response(client.license.post_start_basic(platform_arguments(args))) },
      "license.post_start_trial"               => Handler.new { |client, args| response(client.license.post_start_trial(platform_arguments(args))) },
      "migration.deprecations"                 => Handler.new { |client, args| response(client.migration.deprecations(platform_arguments(args))) },
      "migration.get_feature_upgrade_status"   => Handler.new { |client, args| response(client.migration.get_feature_upgrade_status(platform_arguments(args))) },
      "migration.post_feature_upgrade"         => Handler.new { |client, args| response(client.migration.post_feature_upgrade(platform_arguments(args))) },
      "search_application.delete"              => Handler.new { |client, args| response(client.search_application.delete(platform_arguments(args))) },
      "search_application.get"                 => Handler.new { |client, args| response(client.search_application.get(platform_arguments(args))) },
      "search_application.list"                => Handler.new { |client, args| response(client.search_application.list(platform_arguments(args))) },
      "search_application.put"                 => Handler.new { |client, args| response(client.search_application.put(platform_arguments(args))) },
      "search_application.render_query"        => Handler.new { |client, args| response(client.search_application.render_query(platform_arguments(args))) },
      "search_application.search"              => Handler.new { |client, args| response(client.search_application.search(platform_arguments(args))) },
      "searchable_snapshots.cache_stats"       => Handler.new { |client, args| response(client.searchable_snapshots.cache_stats(platform_arguments(args))) },
      "searchable_snapshots.clear_cache"       => Handler.new { |client, args| response(client.searchable_snapshots.clear_cache(platform_arguments(args))) },
      "searchable_snapshots.mount"             => Handler.new { |client, args| response(client.searchable_snapshots.mount(platform_arguments(args))) },
      "searchable_snapshots.stats"             => Handler.new { |client, args| response(client.searchable_snapshots.stats(platform_arguments(args))) },
      "simulate.ingest"                        => Handler.new { |client, args| response(client.simulate.ingest(platform_arguments(args))) },
      "snapshot.cleanup_repository"            => Handler.new { |client, args| response(client.snapshot.cleanup_repository(platform_arguments(args))) },
      "snapshot.clone"                         => Handler.new { |client, args| response(client.snapshot.clone(platform_arguments(args))) },
      "snapshot.create"                        => Handler.new { |client, args| response(client.snapshot.create(platform_arguments(args))) },
      "snapshot.create_repository"             => Handler.new { |client, args| response(client.snapshot.create_repository(platform_arguments(args))) },
      "snapshot.delete"                        => Handler.new { |client, args| response(client.snapshot.delete(platform_arguments(args))) },
      "snapshot.delete_repository"             => Handler.new { |client, args| response(client.snapshot.delete_repository(platform_arguments(args))) },
      "snapshot.get"                           => Handler.new { |client, args| response(client.snapshot.get(platform_arguments(args))) },
      "snapshot.get_repository"                => Handler.new { |client, args| response(client.snapshot.get_repository(platform_arguments(args))) },
      "snapshot.repository_analyze"            => Handler.new { |client, args| response(client.snapshot.repository_analyze(platform_arguments(args))) },
      "snapshot.restore"                       => Handler.new { |client, args| response(client.snapshot.restore(platform_arguments(args))) },
      "snapshot.status"                        => Handler.new { |client, args| response(client.snapshot.status(platform_arguments(args))) },
      "snapshot.verify_repository"             => Handler.new { |client, args| response(client.snapshot.verify_repository(platform_arguments(args))) },
      "ssl.certificates"                       => Handler.new { |client, args| response(client.ssl.certificates(platform_arguments(args))) },
      "streams.logs_disable"                   => Handler.new { |client, args| response(client.streams.logs_disable(platform_arguments(args))) },
      "streams.logs_enable"                    => Handler.new { |client, args| response(client.streams.logs_enable(platform_arguments(args))) },
      "streams.status"                         => Handler.new { |client, args| response(client.streams.status(platform_arguments(args))) },
      "text_structure.find_field_structure"    => Handler.new { |client, args| response(client.text_structure.find_field_structure(platform_arguments(args))) },
      "text_structure.find_message_structure"  => Handler.new { |client, args| response(client.text_structure.find_message_structure(platform_arguments(args))) },
      "text_structure.find_structure"          => Handler.new { |client, args| response(client.text_structure.find_structure(platform_arguments(args))) },
      "text_structure.test_grok_pattern"       => Handler.new { |client, args| response(client.text_structure.test_grok_pattern(platform_arguments(args))) },
      "transform.delete_transform"             => Handler.new { |client, args| response(client.transform.delete_transform(platform_arguments(args))) },
      "transform.get_node_stats"               => Handler.new { |client, args| response(client.transform.get_node_stats(platform_arguments(args))) },
      "transform.get_transform"                => Handler.new { |client, args| response(client.transform.get_transform(platform_arguments(args))) },
      "transform.get_transform_stats"          => Handler.new { |client, args| response(client.transform.get_transform_stats(platform_arguments(args))) },
      "transform.preview_transform"            => Handler.new { |client, args| response(client.transform.preview_transform(platform_arguments(args))) },
      "transform.put_transform"                => Handler.new { |client, args| response(client.transform.put_transform(platform_arguments(args))) },
      "transform.reset_transform"              => Handler.new { |client, args| response(client.transform.reset_transform(platform_arguments(args))) },
      "transform.schedule_now_transform"       => Handler.new { |client, args| response(client.transform.schedule_now_transform(platform_arguments(args))) },
      "transform.start_transform"              => Handler.new { |client, args| response(client.transform.start_transform(platform_arguments(args))) },
      "transform.stop_transform"               => Handler.new { |client, args| response(client.transform.stop_transform(platform_arguments(args))) },
      "transform.update_transform"             => Handler.new { |client, args| response(client.transform.update_transform(platform_arguments(args))) },
      "transform.upgrade_transforms"           => Handler.new { |client, args| response(client.transform.upgrade_transforms(platform_arguments(args))) },
      "xpack.info"                             => Handler.new { |client, args| response(client.xpack.info(platform_arguments(args))) },
    }

    # The tests write `ignore` as a list of statuses, which the client reads as a
    # comma-separated String here, and give some object bodies as JSON text.
    private def self.platform_arguments(args : Args) : Hash(Symbol, Value)
      result = arguments(args)
      if (ignore = result[:ignore]?).is_a?(Array(JSON::Any))
        result[:ignore] = ignore.join(",")
      end
      if (body = result[:body]?).is_a?(String) && body.lstrip.starts_with?('{')
        result[:body] = JSON.parse(body).as_h
      end
      result
    end
  end
end
