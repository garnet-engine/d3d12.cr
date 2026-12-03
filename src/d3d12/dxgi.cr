module D3D12
  # Reports whether `GARNET_D3D12_WARP=1` asks for the WARP software adapter.
  def self.warp_requested? : Bool
    ENV["GARNET_D3D12_WARP"]? == "1"
  end

  # Description of a DXGI adapter.
  record AdapterDesc, name : String, vendor_id : UInt32, device_id : UInt32,
    dedicated_video_memory : UInt64, dedicated_system_memory : UInt64,
    shared_system_memory : UInt64, flags : AdapterFlags do
    # Reports whether this is a software adapter such as WARP.
    def software? : Bool
      flags.software?
    end
  end

  # `IDXGIAdapter1`.
  class Adapter < COMObject
    def self.iid : LibD3D12::GUID
      IID::Adapter1
    end

    def desc : AdapterDesc
      native = LibD3D12::AdapterDesc1.new
      hr = vcall(VTable::Adapter1::GetDesc1, Proc(Void*, LibD3D12::AdapterDesc1*, Int32), pointerof(native))
      D3D12.check(hr, "IDXGIAdapter1::GetDesc1")
      chars = native.description.to_slice
      length = chars.index(0_u16) || chars.size
      AdapterDesc.new(String.from_utf16(chars[0, length]), native.vendor_id, native.device_id,
        native.dedicated_video_memory.to_u64, native.dedicated_system_memory.to_u64,
        native.shared_system_memory.to_u64, AdapterFlags.new(native.flags.to_i32))
    end

    # Reports whether a Direct3D 12 device can be created on this adapter.
    def supports_d3d12?(feature_level : FeatureLevel = FeatureLevel::Level11_0) : Bool
      iid = IID::Device
      LibD3D12.create_device(to_unsafe, feature_level, pointerof(iid), Pointer(Void*).null) >= 0
    end
  end

  # `IDXGIFactory4`: adapter enumeration and swapchain creation.
  class Factory < COMObject
    def self.iid : LibD3D12::GUID
      IID::Factory4
    end

    # Creates a DXGI factory, with DXGI's debug layer when *debug* is true
    # and it is installed.
    def self.create(debug : Bool = false) : Factory
      iid = IID::Factory4
      flags = debug ? LibD3D12::DXGI_CREATE_FACTORY_DEBUG : 0_u32
      hr = LibD3D12.create_dxgi_factory2(flags, pointerof(iid), out ptr)
      if hr < 0 && debug
        hr = LibD3D12.create_dxgi_factory2(0_u32, pointerof(iid), pointerof(ptr))
      end
      D3D12.check(hr, "CreateDXGIFactory2")
      new(ptr)
    end

    # All adapters, in DXGI's order (the primary display adapter first).
    def adapters : Array(Adapter)
      list = [] of Adapter
      index = 0_u32
      loop do
        ptr = Pointer(Void).null
        hr = vcall(VTable::Factory4::EnumAdapters1, Proc(Void*, UInt32, Void**, Int32), index, pointerof(ptr))
        break if hr.to_u32! == 0x887a0002_u32 # DXGI_ERROR_NOT_FOUND
        D3D12.check(hr, "IDXGIFactory1::EnumAdapters1")
        list << Adapter.new(ptr)
        index += 1
      end
      list
    end

    # The first hardware adapter that supports Direct3D 12, or `nil`.
    def hardware_adapter?(feature_level : FeatureLevel = FeatureLevel::Level11_0) : Adapter?
      found = nil
      adapters.each do |adapter|
        if found.nil? && !adapter.desc.software? && adapter.supports_d3d12?(feature_level)
          found = adapter
        else
          adapter.release
        end
      end
      found
    end

    # The WARP software rasteriser adapter.
    def warp_adapter : Adapter
      iid = IID::Adapter1
      ptr = Pointer(Void).null
      hr = vcall(VTable::Factory4::EnumWarpAdapter, Proc(Void*, LibD3D12::GUID*, Void**, Int32), pointerof(iid), pointerof(ptr))
      D3D12.check(hr, "IDXGIFactory4::EnumWarpAdapter")
      Adapter.new(ptr)
    end

    # Picks an adapter: WARP when *warp* is true (by default when
    # `GARNET_D3D12_WARP=1`) or when no hardware adapter supports
    # Direct3D 12, otherwise the first hardware adapter.
    def default_adapter(warp : Bool = D3D12.warp_requested?, feature_level : FeatureLevel = FeatureLevel::Level11_0) : Adapter
      (warp ? nil : hardware_adapter?(feature_level)) || warp_adapter
    end

    # Reports whether presenting with tearing (vsync off on variable
    # refresh displays) is supported, via `IDXGIFactory5`.
    def tearing_supported? : Bool
      factory5 = query?(Factory5)
      return false unless factory5
      allowed = 0
      hr = factory5.check_feature_support(DXGIFeature::PresentAllowTearing, pointerof(allowed).as(Void*), sizeof(Int32).to_u32)
      factory5.release
      hr >= 0 && allowed != 0
    end

    # Creates a flip-model swapchain for *hwnd* that presents through *queue*.
    def create_swap_chain(queue : CommandQueue, hwnd : Void*, desc : LibD3D12::SwapChainDesc1) : SwapChain
      ptr = Pointer(Void).null
      hr = vcall(VTable::Factory4::CreateSwapChainForHwnd,
        Proc(Void*, Void*, Void*, LibD3D12::SwapChainDesc1*, Void*, Void*, Void**, Int32),
        queue.to_unsafe, hwnd, pointerof(desc), Pointer(Void).null, Pointer(Void).null, pointerof(ptr))
      D3D12.check(hr, "IDXGIFactory2::CreateSwapChainForHwnd")
      swap_chain1 = SwapChain1.new(ptr)
      swap_chain = swap_chain1.query(SwapChain)
      swap_chain1.release
      swap_chain
    end

    # Calls `MakeWindowAssociation`; by default it disables DXGI's Alt+Enter
    # fullscreen toggle so the application controls the window mode.
    def make_window_association(hwnd : Void*, flags : UInt32 = LibD3D12::DXGI_MWA_NO_ALT_ENTER) : Nil
      hr = vcall(VTable::Factory4::MakeWindowAssociation, Proc(Void*, Void*, UInt32, Int32), hwnd, flags)
      D3D12.check(hr, "IDXGIFactory::MakeWindowAssociation")
    end
  end

  # `IDXGIFactory5`, for `CheckFeatureSupport`.
  class Factory5 < COMObject
    def self.iid : LibD3D12::GUID
      IID::Factory5
    end

    def check_feature_support(feature : DXGIFeature, data : Void*, size : UInt32) : Int32
      vcall(VTable::Factory5::CheckFeatureSupport, Proc(Void*, DXGIFeature, Void*, UInt32, Int32), feature, data, size)
    end
  end

  # `IDXGISwapChain1`, as returned by `CreateSwapChainForHwnd`.
  class SwapChain1 < COMObject
    def self.iid : LibD3D12::GUID
      IID::SwapChain1
    end
  end

  # `IDXGISwapChain3`: a flip-model swapchain.
  class SwapChain < COMObject
    DXGI_STATUS_OCCLUDED = 0x087a0001

    def self.iid : LibD3D12::GUID
      IID::SwapChain3
    end

    # Presents the current back buffer. *sync_interval* 1 waits for vertical
    # blank, 0 presents immediately (pass `DXGI_PRESENT_ALLOW_TEARING` in
    # *flags* for unthrottled presentation on flip-model swapchains).
    # Returns `false` when the window is occluded and nothing was shown.
    def present(sync_interval : UInt32 = 1_u32, flags : UInt32 = 0_u32) : Bool
      hr = vcall(VTable::SwapChain3::Present, Proc(Void*, UInt32, UInt32, Int32), sync_interval, flags)
      D3D12.check(hr, "IDXGISwapChain::Present")
      hr != DXGI_STATUS_OCCLUDED
    end

    # Back buffer *index* as a resource.
    def buffer(index : Int) : Resource
      iid = IID::Resource
      ptr = Pointer(Void).null
      hr = vcall(VTable::SwapChain3::GetBuffer, Proc(Void*, UInt32, LibD3D12::GUID*, Void**, Int32), index.to_u32, pointerof(iid), pointerof(ptr))
      D3D12.check(hr, "IDXGISwapChain::GetBuffer")
      Resource.new(ptr)
    end

    # Resizes the back buffers. Every reference to the old buffers must be
    # released first. Width or height 0 uses the window's client size; a
    # *buffer_count* of 0 and `Format::Unknown` keep the current values.
    def resize_buffers(width : Int, height : Int, buffer_count : Int = 0, format : Format = Format::Unknown, flags : UInt32 = 0_u32) : Nil
      hr = vcall(VTable::SwapChain3::ResizeBuffers, Proc(Void*, UInt32, UInt32, UInt32, Format, UInt32, Int32),
        buffer_count.to_u32, width.to_u32, height.to_u32, format, flags)
      D3D12.check(hr, "IDXGISwapChain::ResizeBuffers")
    end

    def current_back_buffer_index : Int32
      vcall(VTable::SwapChain3::GetCurrentBackBufferIndex, Proc(Void*, UInt32)).to_i32
    end

    def desc : LibD3D12::SwapChainDesc1
      native = LibD3D12::SwapChainDesc1.new
      hr = vcall(VTable::SwapChain3::GetDesc1, Proc(Void*, LibD3D12::SwapChainDesc1*, Int32), pointerof(native))
      D3D12.check(hr, "IDXGISwapChain1::GetDesc1")
      native
    end
  end
end
