# The indices APIs of the dispatch table, and the calls their tests set up with.
module Elasticsearch::YamlRunner
  module Dispatch
    INDICES = {
      "cluster.health"                     => Handler.new { |client, args| response(client.cluster.health(indices_arguments(args))) },
      "cluster.put_component_template"     => Handler.new { |client, args| response(client.cluster.put_component_template(indices_arguments(args))) },
      "cluster.delete_component_template"  => Handler.new { |client, args| response(client.cluster.delete_component_template(indices_arguments(args))) },
      "indices.add_block"                  => Handler.new { |client, args| response(client.indices.add_block(indices_arguments(args))) },
      "indices.analyze"                    => Handler.new { |client, args| response(client.indices.analyze(indices_arguments(args))) },
      "indices.clear_cache"                => Handler.new { |client, args| response(client.indices.clear_cache(indices_arguments(args))) },
      "indices.clone"                      => Handler.new { |client, args| response(client.indices.clone(indices_arguments(args))) },
      "indices.close"                      => Handler.new { |client, args| response(client.indices.close(indices_arguments(args))) },
      "indices.create"                     => Handler.new { |client, args| response(client.indices.create(indices_arguments(args))) },
      "indices.create_data_stream"         => Handler.new { |client, args| response(client.indices.create_data_stream(indices_arguments(args))) },
      "indices.data_streams_stats"         => Handler.new { |client, args| response(client.indices.data_streams_stats(indices_arguments(args))) },
      "indices.delete"                     => Handler.new { |client, args| response(client.indices.delete(indices_arguments(args))) },
      "indices.delete_alias"               => Handler.new { |client, args| response(client.indices.delete_alias(indices_arguments(args))) },
      "indices.delete_data_lifecycle"      => Handler.new { |client, args| response(client.indices.delete_data_lifecycle(indices_arguments(args))) },
      "indices.delete_data_stream"         => Handler.new { |client, args| response(client.indices.delete_data_stream(indices_arguments(args))) },
      "indices.delete_data_stream_options" => Handler.new { |client, args| response(client.indices.delete_data_stream_options(indices_arguments(args))) },
      "indices.delete_index_template"      => Handler.new { |client, args| response(client.indices.delete_index_template(indices_arguments(args))) },
      "indices.delete_template"            => Handler.new { |client, args| response(client.indices.delete_template(indices_arguments(args))) },
      "indices.disk_usage"                 => Handler.new { |client, args| response(client.indices.disk_usage(indices_arguments(args))) },
      "indices.downsample"                 => Handler.new { |client, args| response(client.indices.downsample(indices_arguments(args))) },
      "indices.exists"                     => Handler.new { |client, args| JSON::Any.new(client.indices.exists(indices_arguments(args))) },
      "indices.exists_alias"               => Handler.new { |client, args| JSON::Any.new(client.indices.exists_alias(indices_arguments(args))) },
      "indices.exists_index_template"      => Handler.new { |client, args| JSON::Any.new(client.indices.exists_index_template(indices_arguments(args))) },
      "indices.exists_template"            => Handler.new { |client, args| JSON::Any.new(client.indices.exists_template(indices_arguments(args))) },
      "indices.explain_data_lifecycle"     => Handler.new { |client, args| response(client.indices.explain_data_lifecycle(indices_arguments(args))) },
      "indices.field_usage_stats"          => Handler.new { |client, args| response(client.indices.field_usage_stats(indices_arguments(args))) },
      "indices.flush"                      => Handler.new { |client, args| response(client.indices.flush(indices_arguments(args))) },
      "indices.forcemerge"                 => Handler.new { |client, args| response(client.indices.forcemerge(indices_arguments(args))) },
      "indices.get"                        => Handler.new { |client, args| response(client.indices.get(indices_arguments(args))) },
      "indices.get_alias"                  => Handler.new { |client, args| response(client.indices.get_alias(indices_arguments(args))) },
      "indices.get_data_lifecycle"         => Handler.new { |client, args| response(client.indices.get_data_lifecycle(indices_arguments(args))) },
      "indices.get_data_lifecycle_stats"   => Handler.new { |client, args| response(client.indices.get_data_lifecycle_stats(indices_arguments(args))) },
      "indices.get_data_stream"            => Handler.new { |client, args| response(client.indices.get_data_stream(indices_arguments(args))) },
      "indices.get_data_stream_mappings"   => Handler.new { |client, args| response(client.indices.get_data_stream_mappings(indices_arguments(args))) },
      "indices.get_data_stream_options"    => Handler.new { |client, args| response(client.indices.get_data_stream_options(indices_arguments(args))) },
      "indices.get_data_stream_settings"   => Handler.new { |client, args| response(client.indices.get_data_stream_settings(indices_arguments(args))) },
      "indices.get_index_template"         => Handler.new { |client, args| response(client.indices.get_index_template(indices_arguments(args))) },
      "indices.get_mapping"                => Handler.new { |client, args| response(client.indices.get_mapping(indices_arguments(args))) },
      "indices.get_settings"               => Handler.new { |client, args| response(client.indices.get_settings(indices_arguments(args))) },
      "indices.get_template"               => Handler.new { |client, args| response(client.indices.get_template(indices_arguments(args))) },
      "indices.migrate_to_data_stream"     => Handler.new { |client, args| response(client.indices.migrate_to_data_stream(indices_arguments(args))) },
      "indices.modify_data_stream"         => Handler.new { |client, args| response(client.indices.modify_data_stream(indices_arguments(args))) },
      "indices.open"                       => Handler.new { |client, args| response(client.indices.open(indices_arguments(args))) },
      "indices.put_alias"                  => Handler.new { |client, args| response(client.indices.put_alias(indices_arguments(args))) },
      "indices.put_data_lifecycle"         => Handler.new { |client, args| response(client.indices.put_data_lifecycle(indices_arguments(args))) },
      "indices.put_data_stream_mappings"   => Handler.new { |client, args| response(client.indices.put_data_stream_mappings(indices_arguments(args))) },
      "indices.put_data_stream_options"    => Handler.new { |client, args| response(client.indices.put_data_stream_options(indices_arguments(args))) },
      "indices.put_data_stream_settings"   => Handler.new { |client, args| response(client.indices.put_data_stream_settings(indices_arguments(args))) },
      "indices.put_index_template"         => Handler.new { |client, args| response(client.indices.put_index_template(indices_arguments(args))) },
      "indices.put_mapping"                => Handler.new { |client, args| response(client.indices.put_mapping(indices_arguments(args))) },
      "indices.put_settings"               => Handler.new { |client, args| response(client.indices.put_settings(indices_arguments(args))) },
      "indices.put_template"               => Handler.new { |client, args| response(client.indices.put_template(indices_arguments(args))) },
      "indices.recovery"                   => Handler.new { |client, args| response(client.indices.recovery(indices_arguments(args))) },
      "indices.refresh"                    => Handler.new { |client, args| response(client.indices.refresh(refresh_arguments(args))) },
      "indices.remove_block"               => Handler.new { |client, args| response(client.indices.remove_block(indices_arguments(args))) },
      "indices.resolve_cluster"            => Handler.new { |client, args| response(client.indices.resolve_cluster(indices_arguments(args))) },
      "indices.resolve_index"              => Handler.new { |client, args| response(client.indices.resolve_index(indices_arguments(args))) },
      "indices.rollover"                   => Handler.new { |client, args| response(client.indices.rollover(indices_arguments(args))) },
      "indices.segments"                   => Handler.new { |client, args| response(client.indices.segments(indices_arguments(args))) },
      "indices.shard_stores"               => Handler.new { |client, args| response(client.indices.shard_stores(indices_arguments(args))) },
      "indices.shrink"                     => Handler.new { |client, args| response(client.indices.shrink(indices_arguments(args))) },
      "indices.simulate_index_template"    => Handler.new { |client, args| response(client.indices.simulate_index_template(indices_arguments(args))) },
      "indices.simulate_template"          => Handler.new { |client, args| response(client.indices.simulate_template(indices_arguments(args))) },
      "indices.split"                      => Handler.new { |client, args| response(client.indices.split(indices_arguments(args))) },
      "indices.stats"                      => Handler.new { |client, args| response(client.indices.stats(indices_arguments(args))) },
      "indices.update_aliases"             => Handler.new { |client, args| response(client.indices.update_aliases(indices_arguments(args))) },
    }

    # The tests write `ignore` as a list of statuses, which the client reads as a
    # comma-separated String here.
    private def self.indices_arguments(args : Args) : Hash(Symbol, Value)
      result = arguments(args)
      if (ignore = result[:ignore]?).is_a?(Array(JSON::Any))
        result[:ignore] = ignore.join(",")
      end
      result
    end
  end
end
