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

      getter nodes : Array(Node)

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
      end

      def mark_alive(node : Node) : Nil
        @lock.synchronize do
          node.failures = 0
          node.dead_until = nil
        end
      end

      # Closes the connections of every node, see `Pool#close`.
      def close : Nil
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
