module Elasticsearch
  # Subclass and pass as the `:token_provider` setting to authenticate with short-lived
  # bearer tokens, such as OAuth access tokens or JWTs.
  #
  # `token` is called once for each request, in the requesting fiber, and its value is sent
  # as `Authorization: Bearer <token>`; retries of that request reuse it. One provider is
  # shared by the client, its namespaces and `with_options` children, so it must be
  # fiber-safe. An exception raised by `token` reaches the caller and nothing is sent.
  abstract class TokenProvider
    abstract def token : String

    # Subclasses usually cache the token in an instance variable, so only the class is printed.
    def inspect(io : IO) : Nil
      io << "#<" << self.class.name << ">"
    end

    def to_s(io : IO) : Nil
      inspect(io)
    end

    def pretty_print(pp) : Nil
      pp.text(inspect)
    end
  end
end
