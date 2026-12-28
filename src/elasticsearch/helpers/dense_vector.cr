require "base64"

module Elasticsearch
  module Helpers
    # Packs a `dense_vector` of `float` elements into the base64 string of its
    # values as big-endian `Float32`, which is smaller and faster to parse than a
    # JSON array. Indexing this form needs Elasticsearch 9.3+.
    #
    # ```
    # Elasticsearch::Helpers.pack_dense_vector([0.5, 10, 6]) # => "PwAAAEEgAABAwAAA"
    # ```
    #
    # Raises ArgumentError for an empty vector, and for a value that is NaN,
    # infinite or outside the `Float32` range.
    def self.pack_dense_vector(vector : Array | Slice) : String
      raise ArgumentError.new("Cannot pack an empty vector") if vector.empty?
      io = IO::Memory.new(vector.size * sizeof(Float32))
      vector.each do |value|
        io.write_bytes(dense_vector_element(value), IO::ByteFormat::BigEndian)
      end
      Base64.strict_encode(io.to_slice)
    end

    # The reverse of `pack_dense_vector`. Raises ArgumentError for invalid base64,
    # or when the decoded length is not a multiple of 4 bytes.
    def self.unpack_dense_vector(string : String) : Array(Float32)
      bytes = begin
        Base64.decode(string)
      rescue ex : Base64::Error
        raise ArgumentError.new("Invalid base64 vector: #{ex.message}")
      end
      unless bytes.size.divisible_by?(sizeof(Float32))
        raise ArgumentError.new("Packed vector has #{bytes.size} bytes, not a multiple of 4")
      end
      Array(Float32).new(bytes.size // sizeof(Float32)) do |i|
        IO::ByteFormat::BigEndian.decode(Float32, bytes + i * sizeof(Float32))
      end
    end

    # The `Number` restriction keeps Strings, which also have `to_f64`, out.
    private def self.dense_vector_element(value : Number) : Float32
      float = value.to_f64
      # false for NaN and the infinities too
      unless float.abs <= Float32::MAX
        raise ArgumentError.new("Vector value #{value} is not a finite Float32")
      end
      float.to_f32
    end
  end
end
