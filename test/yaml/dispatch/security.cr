# The security APIs of the dispatch table; see test/yaml/secured_spec.cr.
module Elasticsearch::YamlRunner
  module Dispatch
    SECURITY = {
      "security.activate_user_profile"        => Handler.new { |client, args| response(client.security.activate_user_profile(platform_arguments(args))) },
      "security.authenticate"                 => Handler.new { |client, args| response(client.security.authenticate(platform_arguments(args))) },
      "security.bulk_delete_role"             => Handler.new { |client, args| response(client.security.bulk_delete_role(platform_arguments(args))) },
      "security.bulk_put_role"                => Handler.new { |client, args| response(client.security.bulk_put_role(platform_arguments(args))) },
      "security.bulk_update_api_keys"         => Handler.new { |client, args| response(client.security.bulk_update_api_keys(platform_arguments(args))) },
      "security.change_password"              => Handler.new { |client, args| response(client.security.change_password(platform_arguments(args))) },
      "security.clear_api_key_cache"          => Handler.new { |client, args| response(client.security.clear_api_key_cache(platform_arguments(args))) },
      "security.clear_cached_privileges"      => Handler.new { |client, args| response(client.security.clear_cached_privileges(platform_arguments(args))) },
      "security.clear_cached_roles"           => Handler.new { |client, args| response(client.security.clear_cached_roles(platform_arguments(args))) },
      "security.clear_cached_service_tokens"  => Handler.new { |client, args| response(client.security.clear_cached_service_tokens(platform_arguments(args))) },
      "security.create_api_key"               => Handler.new { |client, args| response(client.security.create_api_key(platform_arguments(args))) },
      "security.create_cross_cluster_api_key" => Handler.new { |client, args| response(client.security.create_cross_cluster_api_key(platform_arguments(args))) },
      "security.create_service_token"         => Handler.new { |client, args| response(client.security.create_service_token(platform_arguments(args))) },
      "security.delete_privileges"            => Handler.new { |client, args| response(client.security.delete_privileges(platform_arguments(args))) },
      "security.delete_role"                  => Handler.new { |client, args| response(client.security.delete_role(platform_arguments(args))) },
      "security.delete_role_mapping"          => Handler.new { |client, args| response(client.security.delete_role_mapping(platform_arguments(args))) },
      "security.delete_service_token"         => Handler.new { |client, args| response(client.security.delete_service_token(platform_arguments(args))) },
      "security.delete_user"                  => Handler.new { |client, args| response(client.security.delete_user(platform_arguments(args))) },
      "security.disable_user"                 => Handler.new { |client, args| response(client.security.disable_user(platform_arguments(args))) },
      "security.disable_user_profile"         => Handler.new { |client, args| response(client.security.disable_user_profile(platform_arguments(args))) },
      "security.enable_user"                  => Handler.new { |client, args| response(client.security.enable_user(platform_arguments(args))) },
      "security.enable_user_profile"          => Handler.new { |client, args| response(client.security.enable_user_profile(platform_arguments(args))) },
      "security.get_api_key"                  => Handler.new { |client, args| response(client.security.get_api_key(platform_arguments(args))) },
      "security.get_builtin_privileges"       => Handler.new { |client, args| response(client.security.get_builtin_privileges(platform_arguments(args))) },
      "security.get_privileges"               => Handler.new { |client, args| response(client.security.get_privileges(platform_arguments(args))) },
      "security.get_role"                     => Handler.new { |client, args| response(client.security.get_role(platform_arguments(args))) },
      "security.get_role_mapping"             => Handler.new { |client, args| response(client.security.get_role_mapping(present_arguments(args))) },
      "security.get_service_accounts"         => Handler.new { |client, args| response(client.security.get_service_accounts(platform_arguments(args))) },
      "security.get_service_credentials"      => Handler.new { |client, args| response(client.security.get_service_credentials(platform_arguments(args))) },
      "security.get_settings"                 => Handler.new { |client, args| response(client.security.get_settings(platform_arguments(args))) },
      "security.get_stats"                    => Handler.new { |client, args| response(client.security.get_stats(platform_arguments(args))) },
      "security.get_token"                    => Handler.new { |client, args| response(client.security.get_token(platform_arguments(args))) },
      "security.get_user"                     => Handler.new { |client, args| response(client.security.get_user(platform_arguments(args))) },
      "security.get_user_privileges"          => Handler.new { |client, args| response(client.security.get_user_privileges(platform_arguments(args))) },
      "security.get_user_profile"             => Handler.new { |client, args| response(client.security.get_user_profile(platform_arguments(args))) },
      "security.grant_api_key"                => Handler.new { |client, args| response(client.security.grant_api_key(platform_arguments(args))) },
      "security.has_privileges"               => Handler.new { |client, args| response(client.security.has_privileges(platform_arguments(args))) },
      "security.has_privileges_user_profile"  => Handler.new { |client, args| response(client.security.has_privileges_user_profile(platform_arguments(args))) },
      "security.invalidate_api_key"           => Handler.new { |client, args| response(client.security.invalidate_api_key(platform_arguments(args))) },
      "security.invalidate_token"             => Handler.new { |client, args| response(client.security.invalidate_token(platform_arguments(args))) },
      "security.put_privileges"               => Handler.new { |client, args| response(client.security.put_privileges(platform_arguments(args))) },
      "security.put_role"                     => Handler.new { |client, args| response(client.security.put_role(platform_arguments(args))) },
      "security.put_role_mapping"             => Handler.new { |client, args| response(client.security.put_role_mapping(platform_arguments(args))) },
      "security.put_user"                     => Handler.new { |client, args| response(client.security.put_user(platform_arguments(args))) },
      "security.query_api_keys"               => Handler.new { |client, args| response(client.security.query_api_keys(platform_arguments(args))) },
      "security.query_role"                   => Handler.new { |client, args| response(client.security.query_role(platform_arguments(args))) },
      "security.query_user"                   => Handler.new { |client, args| response(client.security.query_user(platform_arguments(args))) },
      "security.suggest_user_profiles"        => Handler.new { |client, args| response(client.security.suggest_user_profiles(platform_arguments(args))) },
      "security.update_api_key"               => Handler.new { |client, args| response(client.security.update_api_key(platform_arguments(args))) },
      "security.update_cross_cluster_api_key" => Handler.new { |client, args| response(client.security.update_cross_cluster_api_key(platform_arguments(args))) },
      "security.update_settings"              => Handler.new { |client, args| response(client.security.update_settings(platform_arguments(args))) },
      "security.update_user_profile_data"     => Handler.new { |client, args| response(client.security.update_user_profile_data(platform_arguments(args))) },
    }

    # Without the arguments whose value is empty: the tests write an empty `name`
    # for "all role mappings".
    private def self.present_arguments(args : Args) : Hash(Symbol, Value)
      platform_arguments(args).reject { |_, value| value.nil? || value == "" }
    end
  end
end
