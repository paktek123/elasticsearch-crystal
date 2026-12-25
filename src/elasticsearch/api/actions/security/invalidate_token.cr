module Elasticsearch
  module API
    module Security
      module Actions
        # Invalidate access or refresh tokens. *body* (token, refresh_token, realm_name
        # or username) is required.
        #
        # `realm_name` on its own invalidates every token in the realm; add `username`
        # to limit it to one user. Elasticsearch ignores blank fields, which would widen
        # the request, so in a Hash, NamedTuple or `JSON::Any` body a selector that is
        # present but blank or nil raises `ArgumentError`. A String body is sent as is
        # and is not checked.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-invalidate-token.html
        #
        def invalidate_token(arguments = {} of Symbol => String)
          body = arguments[:body]?
          fields = body.is_a?(JSON::Any) ? body.raw : body
          if fields.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          if fields.is_a?(Hash) || fields.is_a?(NamedTuple)
            fields.each do |key, value|
              # nil and `JSON::Any` null both stringify to ""
              if {"token", "refresh_token", "realm_name", "username"}.includes?(key.to_s) && value.to_s.blank?
                raise ArgumentError.new("Body field '#{key}' must not be blank")
              end
            end
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("DELETE", "_security/oauth2/token", params, arguments[:body]?).body
        end
      end
    end
  end
end
