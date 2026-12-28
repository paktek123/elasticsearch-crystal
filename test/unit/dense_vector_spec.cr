require "../spec_helper_base"

describe "Elasticsearch::Helpers.pack_dense_vector" do
  it "encodes the values as big-endian Float32" do
    Elasticsearch::Helpers.pack_dense_vector([0.5, 10, 6]).should eq "PwAAAEEgAABAwAAA"
    Elasticsearch::Helpers.pack_dense_vector(Slice[0.5_f32, 10_f32, 6_f32]).should eq "PwAAAEEgAABAwAAA"
  end

  it "round trips through unpack_dense_vector" do
    vector = [-1.5_f32, 0_f32, 3.25_f32, Float32::MAX, Float32::MIN]
    packed = Elasticsearch::Helpers.pack_dense_vector(vector)
    Elasticsearch::Helpers.unpack_dense_vector(packed).should eq vector
  end

  it "rejects an empty vector" do
    expect_raises(ArgumentError, "empty") do
      Elasticsearch::Helpers.pack_dense_vector([] of Float64)
    end
  end

  it "rejects values that are not a finite Float32" do
    [Float64::NAN, Float64::INFINITY, -Float64::INFINITY, 1e39, -1e39].each do |value|
      expect_raises(ArgumentError, "not a finite Float32") do
        Elasticsearch::Helpers.pack_dense_vector([1.0, value])
      end
    end
  end
end

describe "Elasticsearch::Helpers.unpack_dense_vector" do
  it "rejects invalid base64" do
    ["not base64!", "A"].each do |string|
      expect_raises(ArgumentError, "Invalid base64") do
        Elasticsearch::Helpers.unpack_dense_vector(string)
      end
    end
  end

  it "rejects a length that is not a multiple of 4 bytes" do
    expect_raises(ArgumentError, "multiple of 4") do
      Elasticsearch::Helpers.unpack_dense_vector("PwAAAEE=")
    end
  end
end
