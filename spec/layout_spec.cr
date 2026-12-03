require "spec"
require "../src/d3d12"

# Layouts of the native structures must match the Windows SDK (x64); the
# expected sizes were produced by compiling the SDK headers with mingw-w64.
describe "LibD3D12 layouts" do
  it "matches the Windows SDK structure sizes" do
    sizeof(LibD3D12::GUID).should eq(16)
    sizeof(LibD3D12::LUID).should eq(8)
    sizeof(LibD3D12::Rect).should eq(16)
    sizeof(LibD3D12::SampleDesc).should eq(8)
    sizeof(LibD3D12::AdapterDesc1).should eq(312)
    sizeof(LibD3D12::SwapChainDesc1).should eq(48)
    sizeof(LibD3D12::CommandQueueDesc).should eq(16)
    sizeof(LibD3D12::DescriptorHeapDesc).should eq(16)
    sizeof(LibD3D12::CPUDescriptorHandle).should eq(8)
    sizeof(LibD3D12::GPUDescriptorHandle).should eq(8)
    sizeof(LibD3D12::QueryHeapDesc).should eq(12)
    sizeof(LibD3D12::HeapProperties).should eq(20)
    sizeof(LibD3D12::ResourceDesc).should eq(56)
    sizeof(LibD3D12::ClearValue).should eq(20)
    sizeof(LibD3D12::Range).should eq(16)
    sizeof(LibD3D12::Box).should eq(24)
    sizeof(LibD3D12::PlacedSubresourceFootprint).should eq(32)
    sizeof(LibD3D12::TextureCopyLocation).should eq(48)
    sizeof(LibD3D12::ResourceBarrier).should eq(32)
    sizeof(LibD3D12::VertexBufferView).should eq(16)
    sizeof(LibD3D12::IndexBufferView).should eq(16)
    sizeof(LibD3D12::ConstantBufferViewDesc).should eq(16)
    sizeof(LibD3D12::ShaderResourceViewDesc).should eq(40)
    sizeof(LibD3D12::RenderTargetViewDesc).should eq(24)
    sizeof(LibD3D12::DepthStencilViewDesc).should eq(24)
    sizeof(LibD3D12::UnorderedAccessViewDesc).should eq(40)
    sizeof(LibD3D12::SamplerDesc).should eq(52)
    sizeof(LibD3D12::DescriptorRange).should eq(20)
    sizeof(LibD3D12::RootParameter).should eq(32)
    sizeof(LibD3D12::StaticSamplerDesc).should eq(52)
    sizeof(LibD3D12::RootSignatureDesc).should eq(40)
    sizeof(LibD3D12::ShaderBytecode).should eq(16)
    sizeof(LibD3D12::SODeclarationEntry).should eq(24)
    sizeof(LibD3D12::StreamOutputDesc).should eq(32)
    sizeof(LibD3D12::RenderTargetBlendDesc).should eq(40)
    sizeof(LibD3D12::BlendDesc).should eq(328)
    sizeof(LibD3D12::RasterizerDesc).should eq(44)
    sizeof(LibD3D12::DepthStencilDesc).should eq(52)
    sizeof(LibD3D12::InputElementDesc).should eq(32)
    sizeof(LibD3D12::InputLayoutDesc).should eq(16)
    sizeof(LibD3D12::GraphicsPipelineStateDesc).should eq(656)
    sizeof(LibD3D12::ComputePipelineStateDesc).should eq(56)
    sizeof(LibD3D12::Viewport).should eq(24)
    sizeof(LibD3D12::FeatureDataFormatSupport).should eq(12)
    sizeof(LibD3D12::FeatureDataMultisampleQualityLevels).should eq(16)
    sizeof(LibD3D12::Message).should eq(32)
    sizeof(LibD3D12::ShaderMacro).should eq(16)
  end

  it "matches the Windows SDK offsets of nested state and unions" do
    offsetof(LibD3D12::GraphicsPipelineStateDesc, @blend_state).should eq(120)
    offsetof(LibD3D12::GraphicsPipelineStateDesc, @rasterizer_state).should eq(452)
    offsetof(LibD3D12::GraphicsPipelineStateDesc, @input_layout).should eq(552)
    offsetof(LibD3D12::GraphicsPipelineStateDesc, @rtv_formats).should eq(580)
    offsetof(LibD3D12::GraphicsPipelineStateDesc, @flags).should eq(648)
    offsetof(LibD3D12::RootParameter, @shader_visibility).should eq(24)
    offsetof(LibD3D12::TextureCopyLocation, @location).should eq(16)
    offsetof(LibD3D12::ShaderResourceViewDesc, @view).should eq(16)
    offsetof(LibD3D12::AdapterDesc1, @flags).should eq(304)
    offsetof(LibD3D12::ResourceBarrier, @barrier).should eq(8)
  end

  it "keeps COM vtable slots in ABI order" do
    D3D12::VTable::Device::CreateCommittedResource.value.should eq(27)
    D3D12::VTable::GraphicsCommandList::ResourceBarrier.value.should eq(26)
    D3D12::VTable::GraphicsCommandList::ResolveQueryData.value.should eq(54)
    D3D12::VTable::CommandQueue::ExecuteCommandLists.value.should eq(10)
    D3D12::VTable::Factory4::CreateSwapChainForHwnd.value.should eq(15)
    D3D12::VTable::Factory4::EnumWarpAdapter.value.should eq(27)
    D3D12::VTable::SwapChain3::GetCurrentBackBufferIndex.value.should eq(36)
  end
end

describe D3D12::Error do
  it "names the HRESULT and keeps the code" do
    error = expect_raises(D3D12::Error, /ID3D12Device::CreateFence failed: E_INVALIDARG \(0x80070057\)/) do
      D3D12.check(-2147024809, "ID3D12Device::CreateFence")
    end
    error.code.should eq(-2147024809)
    error.hresult.should eq(0x80070057_u32)
    error.device_lost?.should be_false
    D3D12::Error.new(0x887a0005_u32.to_i32!, "Present").device_lost?.should be_true
  end

  it "accepts success codes" do
    D3D12.check(0, "S_OK")
    D3D12.check(1, "S_FALSE")
  end
end
