require "http/client"

module Elasticsearch
  module Transport
    # A small, fiber-safe pool of persistent `HTTP::Client` connections.
    #
    # `HTTP::Client` instances keep their socket alive but are not safe to share
    # between fibers, so each request checks one out and returns it afterwards.
    # Clients are created lazily, up to `size`; further callers wait for a
    # client to be checked in.
    class Pool
      getter size : Int32
      getter host : String
      getter port : Int32
      getter connect_timeout : Float64?
      getter request_timeout : Float64?

      # A checked out connection. `fresh` is true when it has not served a request yet.
      record Lease, client : HTTP::Client, fresh : Bool

      def initialize(@host : String, @port : Int32, @size : Int32 = 10,
                     @connect_timeout : Float64? = nil, @request_timeout : Float64? = nil)
        raise ArgumentError.new("pool_size must be at least 1") if @size < 1
        @idle = Channel(HTTP::Client).new(@size)
        @created = 0
        @lock = Mutex.new
        @closed = false
      end

      # Checks out an idle client, creating one while below `size`, otherwise
      # waits for another fiber to return one.
      def checkout : Lease
        raise Exception.new("Elasticsearch transport pool is closed") if @closed
        select
        when client = @idle.receive
          return Lease.new(client, false)
        else
        end
        create = @lock.synchronize { @created < @size ? (@created += 1; true) : false }
        return Lease.new(build_client, true) if create
        Lease.new(@idle.receive, false)
      end

      # Returns a healthy client to the pool.
      def checkin(lease : Lease) : Nil
        if @closed
          lease.client.close
        else
          @idle.send(lease.client)
        end
      end

      # Closes a broken client and frees its slot so a new one can be created.
      def discard(lease : Lease) : Nil
        lease.client.close
        @lock.synchronize { @created -= 1 }
      end

      # Closes all idle connections. Connections that are checked out are closed
      # when they are returned.
      def close : Nil
        @closed = true
        loop do
          select
          when client = @idle.receive
            client.close
          else
            break
          end
        end
      end

      private def build_client : HTTP::Client
        client = HTTP::Client.new(@host, @port)
        @connect_timeout.try { |t| client.connect_timeout = t.seconds }
        @request_timeout.try do |t|
          client.read_timeout = t.seconds
          client.write_timeout = t.seconds
        end
        client
      end
    end
  end
end
