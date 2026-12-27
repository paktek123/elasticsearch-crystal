require "./pool"

module Elasticsearch
  module Transport
    # The nodes of a cluster, each with its own connection `Pool`. Hands them out
    # round-robin and skips a failed node for a capped exponential backoff.
    #
    # Safe to use from parallel fibers: the rotation and the dead/live state of the
    # nodes are guarded by a lock.
    class NodePool
      class Node
        getter pool : Pool
        property failures = 0
        # Time on the pool's clock until which the node is skipped, nil while it is live.
        property dead_until : Time::Span?

        def initialize(@pool : Pool)
        end
      end

      # Replaced as a whole by `replace`, never changed in place.
      getter nodes : Array(Node)

      # Called after a node was marked dead.
      property on_failure : Proc(Nil)?

      # Closed by `close`.
      getter closed = Channel(Nil).new

      # Monotonic time since the pool was built; replaceable in specs.
      property clock : -> Time::Span

      def initialize(pools : Array(Pool), @backoff_factor : Float64 = 1.0, @max_backoff : Float64 = 30.0)
        @nodes = pools.map { |pool| Node.new(pool) }
        # A random start, so that short-lived clients do not all begin with the first node
        @cursor = Random.rand(@nodes.size).as(Int32)
        @lock = Mutex.new
        started = NodePool.monotonic
        @clock = -> { NodePool.monotonic - started }
      end

      # The next live node in turn. When every node is dead, the one due back soonest.
      def next_node : Node
        @lock.synchronize do
          now = @clock.call
          @nodes.size.times do
            node = @nodes[@cursor]
            @cursor = (@cursor + 1) % @nodes.size
            due = node.dead_until
            return node if due.nil? || due <= now
          end
          @nodes.min_by { |node| node.dead_until || now }
        end
      end

      # Skips `node` for `factor * 2 ** (failures - 1)` seconds, at most `max_backoff`.
      def mark_dead(node : Node) : Nil
        @lock.synchronize do
          node.failures += 1
          backoff = Math.min(@backoff_factor * 2.0 ** (node.failures - 1), @max_backoff)
          node.dead_until = @clock.call + backoff.seconds
        end
        @on_failure.try &.call
      end

      def mark_alive(node : Node) : Nil
        @lock.synchronize do
          node.failures = 0
          node.dead_until = nil
        end
      end

      # Makes `addresses` the nodes. The node of an address already present is kept,
      # with its connections and dead state; the pools of removed nodes are retired,
      # see `Pool#retire`. Does nothing for an empty list or once closed.
      def replace(addresses : Array({String, Int32}), new_pool : Proc(String, Int32, Pool)) : Nil
        removed = @lock.synchronize do
          next if addresses.empty? || closed?
          current = @nodes.index_by { |node| {node.pool.host, node.pool.port} }
          previous = @nodes
          @nodes = addresses.map { |(host, port)| current[{host, port}]? || Node.new(new_pool.call(host, port)) }
          @cursor %= @nodes.size
          previous - @nodes
        end
        removed.try &.each &.pool.retire
      end

      def closed? : Bool
        @closed.closed?
      end

      # Closes the connections of every node, see `Pool#close`.
      def close : Nil
        @lock.synchronize { @closed.close }
        @nodes.each &.pool.close
      end

      # Time.monotonic is deprecated since Crystal 1.19 in favour of Time.instant.
      def self.monotonic
        {% if compare_versions(Crystal::VERSION, "1.19.0") >= 0 %}
          Time.instant.duration_since(ORIGIN)
        {% else %}
          Time.monotonic
        {% end %}
      end

      {% if compare_versions(Crystal::VERSION, "1.19.0") >= 0 %}
        private ORIGIN = Time.instant
      {% end %}
    end
  end
end
