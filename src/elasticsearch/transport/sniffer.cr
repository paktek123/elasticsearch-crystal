require "json"
require "./node_pool"

module Elasticsearch
  module Transport
    # Replaces the nodes of a `NodePool` with those `GET /_nodes/_all/http` reports.
    #
    # A failed or empty sniff keeps the current nodes. Sniffs do not overlap, nor
    # start within `min_delay` of the previous one. `headers` is called for each
    # request; if it raises, that counts as a failed sniff.
    class Sniffer
      PATH = "/_nodes/_all/http"

      # Hostnames, IPv4 and IPv6 addresses; no userinfo, whitespace or control characters.
      HOST = /\A[A-Za-z0-9._:%-]+\z/

      # Time on the node pool's clock when the last sniff started.
      @last : Time::Span?
      @running = false

      # Seeds that had to be asked because no current node answered; they stay nodes.
      @kept = [] of {String, Int32}

      def initialize(@nodes : NodePool, @seeds : Array({String, Int32}), @headers : Proc(HTTP::Headers), @new_pool : Proc(String, Int32, Pool),
                     @timeout : Float64, @min_delay : Float64, @on_start : Bool = false,
                     on_failure : Bool = false, @interval : Float64? = nil)
        @lock = Mutex.new
        # In a fiber, so that the failed request is retried without waiting
        @nodes.on_failure = -> { spawn { sniff }; nil } if on_failure
      end

      # Sniffs now when `on_start` is set, and starts the interval fiber, which
      # ends when the node pool is closed.
      def start : Nil
        sniff if @on_start
        return unless interval = @interval
        spawn do
          until @nodes.closed?
            select
            when @nodes.closed.receive?
            when timeout(interval.seconds)
              sniff
            end
          end
        end
      end

      # Asks the live nodes first, one at a time, until one gives a usable list. When
      # none does, asks the seeds; a seed that answers is kept as a node from then on,
      # as the published addresses may not be reachable from here. Never raises.
      def sniff : Nil
        return unless claim
        begin
          dead, live = @nodes.nodes.partition(&.dead_until)
          pools = (live + dead).map(&.pool)
          return if pools.any? { |pool| sniff_from(pool) }

          @seeds.each do |(host, port)|
            next if pools.any? { |pool| pool.host == host && pool.port == port }
            break if sniff_from(@new_pool.call(host, port), seed: true)
          end
        ensure
          @lock.synchronize { @running = false }
        end
      end

      # True when there is nothing left to ask: the nodes were replaced, or the node
      # pool is closed.
      private def sniff_from(pool : Pool, seed : Bool = false) : Bool
        return true if @nodes.closed?
        addresses = fetch(pool)
        return false if addresses.empty?
        @kept |= [{pool.host, pool.port}] if seed
        @nodes.replace(addresses | @kept, @new_pool)
        true
      rescue ex
        # The class only: a message may quote a header or the response
        Elasticsearch::Log.warn { "Sniffing #{pool.host}:#{pool.port} failed: #{ex.class}" }
        false
      end

      # The `{host, port}` of every node that is not a dedicated master.
      def self.parse(body : String) : Array({String, Int32})
        addresses = JSON.parse(body)["nodes"].as_h.values.compact_map do |info|
          next if info["roles"]?.try(&.as_a.map(&.as_s)) == ["master"]
          info.dig?("http", "publish_address").try { |address| parse_address(address.as_s) }
        end
        addresses.uniq
      end

      # Parses `ip:port` or `hostname/ip:port`, IPv6 in brackets. The hostname is
      # preferred, so that TLS certificate verification works.
      def self.parse_address(address : String) : {String, Int32}?
        name, slash, rest = address.partition('/')
        host, _, port = (slash.empty? ? name : rest).rpartition(':')
        host = name unless slash.empty? || name.empty?
        number = port.to_i?
        host = host.lchop('[').rchop(']')
        return unless HOST.matches?(host) && number && (1..65535).includes?(number)
        {host, number}
      end

      private def claim : Bool
        @lock.synchronize do
          now = @nodes.clock.call
          last = @last
          next false if @running || (last && now - last < @min_delay.seconds)
          @last = now
          @running = true
        end
      end

      # One request on a connection of its own, so `timeout` applies and no pool slot is taken.
      private def fetch(pool : Pool) : Array({String, Int32})
        client = pool.new_client(@timeout)
        client.connect_timeout = @timeout.seconds
        begin
          response = client.exec("GET", PATH, @headers.call)
          raise IO::Error.new("HTTP #{response.status_code}") unless response.success?
          Sniffer.parse(response.body)
        ensure
          client.close
        end
      end
    end
  end
end
