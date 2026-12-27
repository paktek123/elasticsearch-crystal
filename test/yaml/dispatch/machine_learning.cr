# The machine learning APIs of the dispatch table.
module Elasticsearch::YamlRunner
  module Dispatch
    MACHINE_LEARNING = {
      "ml.clear_trained_model_deployment_cache" => Handler.new { |client, args| response(client.ml.clear_trained_model_deployment_cache(platform_arguments(args))) },
      "ml.close_job"                            => Handler.new { |client, args| response(client.ml.close_job(platform_arguments(args))) },
      "ml.delete_calendar"                      => Handler.new { |client, args| response(client.ml.delete_calendar(platform_arguments(args))) },
      "ml.delete_calendar_event"                => Handler.new { |client, args| response(client.ml.delete_calendar_event(platform_arguments(args))) },
      "ml.delete_calendar_job"                  => Handler.new { |client, args| response(client.ml.delete_calendar_job(platform_arguments(args))) },
      "ml.delete_data_frame_analytics"          => Handler.new { |client, args| response(client.ml.delete_data_frame_analytics(platform_arguments(args))) },
      "ml.delete_datafeed"                      => Handler.new { |client, args| response(client.ml.delete_datafeed(platform_arguments(args))) },
      "ml.delete_expired_data"                  => Handler.new { |client, args| response(client.ml.delete_expired_data(platform_arguments(args))) },
      "ml.delete_filter"                        => Handler.new { |client, args| response(client.ml.delete_filter(platform_arguments(args))) },
      "ml.delete_forecast"                      => Handler.new { |client, args| response(client.ml.delete_forecast(platform_arguments(args))) },
      "ml.delete_job"                           => Handler.new { |client, args| response(client.ml.delete_job(platform_arguments(args))) },
      "ml.delete_model_snapshot"                => Handler.new { |client, args| response(client.ml.delete_model_snapshot(platform_arguments(args))) },
      "ml.delete_trained_model"                 => Handler.new { |client, args| response(client.ml.delete_trained_model(platform_arguments(args))) },
      "ml.delete_trained_model_alias"           => Handler.new { |client, args| response(client.ml.delete_trained_model_alias(platform_arguments(args))) },
      "ml.estimate_model_memory"                => Handler.new { |client, args| response(client.ml.estimate_model_memory(platform_arguments(args))) },
      "ml.evaluate_data_frame"                  => Handler.new { |client, args| response(client.ml.evaluate_data_frame(platform_arguments(args))) },
      "ml.explain_data_frame_analytics"         => Handler.new { |client, args| response(client.ml.explain_data_frame_analytics(platform_arguments(args))) },
      "ml.flush_job"                            => Handler.new { |client, args| response(client.ml.flush_job(platform_arguments(args))) },
      "ml.forecast"                             => Handler.new { |client, args| response(client.ml.forecast(platform_arguments(args))) },
      "ml.get_buckets"                          => Handler.new { |client, args| response(client.ml.get_buckets(platform_arguments(args))) },
      "ml.get_calendar_events"                  => Handler.new { |client, args| response(client.ml.get_calendar_events(platform_arguments(args))) },
      "ml.get_calendars"                        => Handler.new { |client, args| response(client.ml.get_calendars(platform_arguments(args))) },
      "ml.get_categories"                       => Handler.new { |client, args| response(client.ml.get_categories(platform_arguments(args))) },
      "ml.get_data_frame_analytics"             => Handler.new { |client, args| response(client.ml.get_data_frame_analytics(platform_arguments(args))) },
      "ml.get_data_frame_analytics_stats"       => Handler.new { |client, args| response(client.ml.get_data_frame_analytics_stats(platform_arguments(args))) },
      "ml.get_datafeed_stats"                   => Handler.new { |client, args| response(client.ml.get_datafeed_stats(platform_arguments(args))) },
      "ml.get_datafeeds"                        => Handler.new { |client, args| response(client.ml.get_datafeeds(platform_arguments(args))) },
      "ml.get_filters"                          => Handler.new { |client, args| response(client.ml.get_filters(platform_arguments(args))) },
      "ml.get_influencers"                      => Handler.new { |client, args| response(client.ml.get_influencers(platform_arguments(args))) },
      "ml.get_job_stats"                        => Handler.new { |client, args| response(client.ml.get_job_stats(platform_arguments(args))) },
      "ml.get_jobs"                             => Handler.new { |client, args| response(client.ml.get_jobs(platform_arguments(args))) },
      "ml.get_memory_stats"                     => Handler.new { |client, args| response(client.ml.get_memory_stats(platform_arguments(args))) },
      "ml.get_model_snapshot_upgrade_stats"     => Handler.new { |client, args| response(client.ml.get_model_snapshot_upgrade_stats(platform_arguments(args))) },
      "ml.get_model_snapshots"                  => Handler.new { |client, args| response(client.ml.get_model_snapshots(platform_arguments(args))) },
      "ml.get_overall_buckets"                  => Handler.new { |client, args| response(client.ml.get_overall_buckets(platform_arguments(args))) },
      "ml.get_records"                          => Handler.new { |client, args| response(client.ml.get_records(platform_arguments(args))) },
      "ml.get_trained_models"                   => Handler.new { |client, args| response(client.ml.get_trained_models(platform_arguments(args))) },
      "ml.get_trained_models_stats"             => Handler.new { |client, args| response(client.ml.get_trained_models_stats(platform_arguments(args))) },
      "ml.infer_trained_model"                  => Handler.new { |client, args| response(client.ml.infer_trained_model(platform_arguments(args))) },
      "ml.info"                                 => Handler.new { |client, args| response(client.ml.info(platform_arguments(args))) },
      "ml.open_job"                             => Handler.new { |client, args| response(client.ml.open_job(platform_arguments(args))) },
      "ml.post_calendar_events"                 => Handler.new { |client, args| response(client.ml.post_calendar_events(platform_arguments(args))) },
      "ml.post_data"                            => Handler.new { |client, args| response(client.ml.post_data(platform_arguments(args))) },
      "ml.preview_data_frame_analytics"         => Handler.new { |client, args| response(client.ml.preview_data_frame_analytics(platform_arguments(args))) },
      "ml.preview_datafeed"                     => Handler.new { |client, args| response(client.ml.preview_datafeed(platform_arguments(args))) },
      "ml.put_calendar"                         => Handler.new { |client, args| response(client.ml.put_calendar(platform_arguments(args))) },
      "ml.put_calendar_job"                     => Handler.new { |client, args| response(client.ml.put_calendar_job(platform_arguments(args))) },
      "ml.put_data_frame_analytics"             => Handler.new { |client, args| response(client.ml.put_data_frame_analytics(platform_arguments(args))) },
      "ml.put_datafeed"                         => Handler.new { |client, args| response(client.ml.put_datafeed(platform_arguments(args))) },
      "ml.put_filter"                           => Handler.new { |client, args| response(client.ml.put_filter(platform_arguments(args))) },
      "ml.put_job"                              => Handler.new { |client, args| response(client.ml.put_job(platform_arguments(args))) },
      "ml.put_trained_model"                    => Handler.new { |client, args| response(client.ml.put_trained_model(platform_arguments(args))) },
      "ml.put_trained_model_alias"              => Handler.new { |client, args| response(client.ml.put_trained_model_alias(platform_arguments(args))) },
      "ml.put_trained_model_definition_part"    => Handler.new { |client, args| response(client.ml.put_trained_model_definition_part(platform_arguments(args))) },
      "ml.put_trained_model_vocabulary"         => Handler.new { |client, args| response(client.ml.put_trained_model_vocabulary(platform_arguments(args))) },
      "ml.reset_job"                            => Handler.new { |client, args| response(client.ml.reset_job(platform_arguments(args))) },
      "ml.revert_model_snapshot"                => Handler.new { |client, args| response(client.ml.revert_model_snapshot(platform_arguments(args))) },
      "ml.set_upgrade_mode"                     => Handler.new { |client, args| response(client.ml.set_upgrade_mode(platform_arguments(args))) },
      "ml.start_data_frame_analytics"           => Handler.new { |client, args| response(client.ml.start_data_frame_analytics(platform_arguments(args))) },
      "ml.start_datafeed"                       => Handler.new { |client, args| response(client.ml.start_datafeed(platform_arguments(args))) },
      "ml.start_trained_model_deployment"       => Handler.new { |client, args| response(client.ml.start_trained_model_deployment(platform_arguments(args))) },
      "ml.stop_data_frame_analytics"            => Handler.new { |client, args| response(client.ml.stop_data_frame_analytics(platform_arguments(args))) },
      "ml.stop_datafeed"                        => Handler.new { |client, args| response(client.ml.stop_datafeed(platform_arguments(args))) },
      "ml.stop_trained_model_deployment"        => Handler.new { |client, args| response(client.ml.stop_trained_model_deployment(platform_arguments(args))) },
      "ml.update_data_frame_analytics"          => Handler.new { |client, args| response(client.ml.update_data_frame_analytics(platform_arguments(args))) },
      "ml.update_datafeed"                      => Handler.new { |client, args| response(client.ml.update_datafeed(platform_arguments(args))) },
      "ml.update_filter"                        => Handler.new { |client, args| response(client.ml.update_filter(platform_arguments(args))) },
      "ml.update_job"                           => Handler.new { |client, args| retry_conflicts { response(client.ml.update_job(platform_arguments(args))) } },
      "ml.update_model_snapshot"                => Handler.new { |client, args| response(client.ml.update_model_snapshot(platform_arguments(args))) },
      "ml.update_trained_model_deployment"      => Handler.new { |client, args| response(client.ml.update_trained_model_deployment(platform_arguments(args))) },
      "ml.upgrade_job_snapshot"                 => Handler.new { |client, args| response(client.ml.upgrade_job_snapshot(platform_arguments(args))) },
    }

    # A job that was just closed may still be saving itself, so an update right
    # after `ml.close_job` can hit a version conflict in Elasticsearch.
    private def self.retry_conflicts(&)
      attempts = 0
      loop do
        return yield
      rescue ex : Elasticsearch::ConflictError
        raise ex if (attempts += 1) >= 5
        sleep 1.second
      end
    end
  end
end
