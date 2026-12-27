require "./connection"
require "./proxy"
require "./node_pool"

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
      getter tls : OpenSSL::SSL::Context::Client?
      getter proxy : Proxy?
      # Seconds a connection may stay idle and still be reused, 0 for no limit.
      getter max_idle_time : Float64
      # Bytes a response body may have when it is read in full, nil for no limit.
      getter max_response_size : Int32?

      # A checked out connection. `fresh` is true when it has not served a request yet.
      record Lease, client : Connection, fresh : Bool

      # Raised by `checkout` when the pool has been closed.
      class PoolClosedError < Exception
        def initialize(message = "Elasticsearch transport pool is closed")
          super(message)
        end
      end

      # Slots are tracked with the `@idle` channel (capacity `size`). It holds
      # idle clients, and `nil` tokens standing for a free slot whose client was
      # discarded, so a fiber blocked in `checkout` is woken either way.
      #
      # Safe to use from fibers running on several threads: `@idle` is a channel,
      # `@created` is guarded by the lock and `@closed` is atomic (1 once closed).
      def initialize(@host : String, @port : Int32, @size : Int32 = 10,
                     @connect_timeout : Float64? = nil, @request_timeout : Float64? = nil,
                     @tls : OpenSSL::SSL::Context::Client? = nil,
                     @proxy : Proxy? = nil, @max_idle_time : Float64 = 0.0,
                     @max_response_size : Int32? = nil)
        raise ArgumentError.new("pool_size must be at least 1") if @size < 1
        @idle = Channel(Connection?).new(@size)
        @created = 0
        @lock = Mutex.new
        @closed = Atomic(Int32).new(0)
        @retired = Atomic(Int32).new(0)
      end

      # Checks out an idle client, creating one while below `size`, otherwise
      # waits for another fiber to return a client or free a slot.
      def checkout : Lease
        raise PoolClosedError.new if closed?
        select
        when slot = @idle.receive
          return lease_for(slot)
        else
        end
        create = @lock.synchronize { @created < @size ? (@created += 1; true) : false }
        return Lease.new(build_client, true) if create
        lease_for(@idle.receive)
      rescue Channel::ClosedError
        raise PoolClosedError.new
      end

      # Returns a healthy client to the pool.
      def checkin(lease : Lease) : Nil
        if closed?
          lease.client.close
        else
          lease.client.idle_since = NodePool.monotonic
          @idle.send(lease.client)
          close_idle if retired?
        end
      rescue Channel::ClosedError
        # closed by another fiber after the check above
        lease.client.close
      end

      # Closes a broken client and frees its slot, waking a fiber waiting in
      # `checkout` so that it can create a new one.
      def discard(lease : Lease) : Nil
        lease.client.close
        @idle.send(nil) unless closed?
      rescue Channel::ClosedError
      end

      # Closes all idle connections and wakes fibers waiting in `checkout`, which
      # raise `PoolClosedError`. Connections that are checked out are closed when
      # they are returned.
      def close : Nil
        @closed.set(1)
        @idle.close
        loop do
          begin
            @idle.receive.try &.close
          rescue Channel::ClosedError
            break
          end
        end
      end

      # For a node that left the cluster: closes idle connections, now and as they
      # are returned. Requests that already hold this pool can still use it.
      def retire : Nil
        @retired.set(1)
        close_idle
      end

      # A client that is not part of the pool, for one request. `request_timeout`
      # (default: the pool's) is applied before the socket opens, so it is honoured.
      # The caller closes it.
      def new_client(request_timeout : Float64? = @request_timeout) : Connection
        client = if proxy = @proxy
                   ProxiedClient.new(@host, @port, @tls, proxy)
                 else
                   Connection.new(@host, @port, tls: @tls)
                 end
        client.max_response_size = @max_response_size
        @connect_timeout.try { |t| client.connect_timeout = t.seconds }
        request_timeout.try do |t|
          client.read_timeout = t.seconds
          client.write_timeout = t.seconds
        end
        client
      end

      private def closed? : Bool
        @closed.get == 1
      end

      private def retired? : Bool
        @retired.get == 1
      end

      # Swaps each idle client for a free slot token.
      private def close_idle : Nil
        taken = [] of Connection?
        while taken.size < @size
          select
          when slot = @idle.receive
            taken << slot
          else
            break
          end
        end
        taken.each do |slot|
          slot.try &.close
          @idle.send(nil)
        end
      rescue Channel::ClosedError
      end

      private def lease_for(slot : Connection?) : Lease
        return Lease.new(build_client, true) unless slot
        return Lease.new(slot, false) unless expired?(slot)
        # A server or load balancer may be about to close it, or already has
        begin
          slot.close
        rescue IO::Error | OpenSSL::SSL::Error
          # it is dropped either way
        end
        Lease.new(build_client, true)
      end

      private def expired?(client : Connection) : Bool
        return false unless @max_idle_time > 0
        return false unless since = client.idle_since
        (NodePool.monotonic - since).total_seconds > @max_idle_time
      end

      private def build_client : Connection
        new_client
      end
    end
  end
end
