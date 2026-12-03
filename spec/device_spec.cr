require "./spec_helper"

{% if flag?(:win32) %}
  describe D3D12::Device do
    it "creates a device on the WARP software adapter" do
      factory = D3D12::Factory.create
      adapter = factory.warp_adapter
      adapter.desc.software?.should be_true
      adapter.desc.name.should_not be_empty
      adapter.supports_d3d12?.should be_true
      device = D3D12::Device.create(adapter)
      device.device_removed_reason.should eq(0)
      device.descriptor_increment(D3D12::DescriptorHeapType::Rtv).should be > 0
      support1, _ = device.format_support(D3D12::Format::R8G8B8A8Unorm)
      support1.render_target?.should be_true
      # Feature level 11 devices render 4x MSAA in every render target format.
      device.multisample_quality_levels(D3D12::Format::R8G8B8A8Unorm, 4).should be > 0
      device.multisample?(D3D12::Format::D32Float, 4).should be_true
      device.multisample?(D3D12::Format::R8G8B8A8Unorm, 1).should be_true
      device.multisample_quality_levels(D3D12::Format::R8G8B8A8Unorm, 64).should eq(0)
      device.release
      device.released?.should be_true
      expect_raises(D3D12::ReleasedError) { device.create_fence }
      adapter.release
      factory.release
    end

    it "lists adapters and picks a default one" do
      factory = D3D12::Factory.create
      factory.adapters.each(&.release)
      adapter = factory.default_adapter
      adapter.supports_d3d12?.should be_true
      adapter.release
      factory.tearing_supported?.should be_a(Bool)
      factory.release
    end

    it "raises D3D12::Error with the HRESULT for invalid calls" do
      with_gpu do |gpu|
        error = expect_raises(D3D12::Error, /CreateCommittedResource/) do
          gpu.device.create_texture_2d(0, 0, D3D12::Format::R8G8B8A8Unorm)
        end
        error.code.should be < 0
      end
    end

    it "queries interfaces and tracks references" do
      with_gpu do |gpu|
        gpu.device.query?(D3D12::Fence).should be_nil
        same = gpu.device.query(D3D12::Device)
        same.to_unsafe.should eq(gpu.device.to_unsafe)
        same.release
        borrowed = D3D12::Fence.borrow(gpu.fence.to_unsafe)
        borrowed.release
        gpu.fence.completed_value.should eq(0)
      end
    end

    it "signals and waits on fences from the CPU" do
      with_gpu do |gpu|
        gpu.fence.wait(5_u64, 10.milliseconds).should be_false
        gpu.fence.signal(5_u64)
        gpu.fence.wait(5_u64).should be_true
        gpu.fence.completed_value.should eq(5)
      end
    end
  end
{% end %}
