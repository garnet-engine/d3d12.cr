require "./spec_helper"

{% if flag?(:win32) %}
  TRIANGLE_HLSL = <<-HLSL
    cbuffer Tint : register(b0) { float4 tint; };

    float4 vs_main(float2 position : POSITION) : SV_Position {
      return float4(position, 0.0, 1.0);
    }

    float4 ps_main(float4 position : SV_Position) : SV_Target {
      return tint;
    }
    HLSL

  describe "rendering on WARP" do
    it "clears a render target and reads it back" do
      with_gpu do |gpu|
        format = D3D12::Format::R8G8B8A8Unorm
        texture = gpu.device.create_texture_2d(8, 8, format, flags: D3D12::ResourceFlags::AllowRenderTarget,
          initial_state: D3D12::ResourceStates::RenderTarget, clear_value: D3D12.clear_color(format, 0, 0, 0, 1))
        heap = gpu.device.create_descriptor_heap(D3D12::DescriptorHeapType::Rtv, 1)
        gpu.device.create_render_target_view(texture, heap.cpu_handle(0))
        gpu.run do |list|
          list.clear_render_target_view(heap.cpu_handle(0), {1.0_f32, 0.5_f32, 0.0_f32, 1.0_f32})
        end
        bytes, pitch = gpu.read_texture(texture, D3D12::ResourceStates::RenderTarget)
        pitch.should eq(256)
        {0, 7}.each do |y|
          {0, 7}.each do |x|
            red, green, blue, alpha = pixel(bytes, pitch, x, y)
            red.should eq(255)
            green.should be_close(128, 1)
            blue.should eq(0)
            alpha.should eq(255)
          end
        end
        heap.release
        texture.release
      end
    end

    it "compiles HLSL with D3DCompile and draws a triangle" do
      with_gpu do |gpu|
        vs = D3D12::Compiler.compile_bytes(TRIANGLE_HLSL, "vs_main", "vs_5_1", name: "triangle.hlsl")
        ps = D3D12::Compiler.compile_bytes(TRIANGLE_HLSL, "ps_main", "ps_5_1", name: "triangle.hlsl")
        vs.size.should be > 0
        # DXBC containers start with "DXBC".
        String.new(vs[0, 4]).should eq("DXBC")

        root = gpu.device.create_root_signature(D3D12::RootSignatureDesc.new([D3D12::RootParameter.constants(4, 0)]))
        desc = D3D12::GraphicsPipelineDesc.new(root, vs, ps)
        desc.input_layout = [D3D12::InputElement.new("POSITION", D3D12::Format::R32G32Float, 0_u32)]
        pipeline = gpu.device.create_graphics_pipeline_state(desc)
        desc.rasterizer = D3D12.rasterizer_desc(D3D12::FillMode::Wireframe)
        desc.blend = D3D12.blend_desc(D3D12.premultiplied_blend_target)
        wireframe = gpu.device.create_graphics_pipeline_state(desc)

        vertices = Slice[-0.5_f32, -0.5_f32, 0.0_f32, 0.5_f32, 0.5_f32, -0.5_f32]
        vertex_buffer = gpu.device.create_buffer(vertices.bytesize, D3D12::HeapType::Upload)
        vertex_buffer.write(vertices.to_unsafe_bytes)
        view = D3D12::VertexBufferView.new(buffer_location: vertex_buffer.gpu_virtual_address,
          size_in_bytes: vertices.bytesize, stride_in_bytes: 8)

        size = 16
        format = D3D12::Format::R8G8B8A8Unorm
        target = gpu.device.create_texture_2d(size, size, format, flags: D3D12::ResourceFlags::AllowRenderTarget,
          initial_state: D3D12::ResourceStates::RenderTarget, clear_value: D3D12.clear_color(format, 0, 0, 0, 1))
        heap = gpu.device.create_descriptor_heap(D3D12::DescriptorHeapType::Rtv, 1)
        gpu.device.create_render_target_view(target, heap.cpu_handle(0))

        gpu.run do |list|
          list.clear_render_target_view(heap.cpu_handle(0), {0.0_f32, 0.0_f32, 0.0_f32, 1.0_f32})
          list.set_render_targets([heap.cpu_handle(0)])
          list.set_viewport(0, 0, size, size)
          list.set_scissor_rect(0, 0, size, size)
          list.set_graphics_root_signature(root)
          list.set_pipeline_state(pipeline)
          list.set_graphics_root_constants(0, Slice[0.0_f32, 1.0_f32, 0.0_f32, 1.0_f32])
          list.set_primitive_topology(D3D12::PrimitiveTopology::Trianglelist)
          list.set_vertex_buffers(0, [view])
          list.draw_instanced(3)
        end

        bytes, pitch = gpu.read_texture(target, D3D12::ResourceStates::RenderTarget)
        pixel(bytes, pitch, 8, 8).should eq({0, 255, 0, 255})
        pixel(bytes, pitch, 0, 0).should eq({0, 0, 0, 255})
        pixel(bytes, pitch, 15, 15).should eq({0, 0, 0, 255})
        # Above the apex, outside the triangle.
        pixel(bytes, pitch, 8, 1).should eq({0, 0, 0, 255})

        [wireframe, pipeline, root, heap, target, vertex_buffer].each(&.release)
      end
    end

    it "reports HLSL diagnostics as a CompileError" do
      error = expect_raises(D3D12::CompileError) do
        D3D12::Compiler.compile("float4 main() : SV_Target { return undefined_name; }", "main", "ps_5_1", name: "broken.hlsl")
      end
      error.diagnostics.should contain("broken.hlsl")
      error.diagnostics.should contain("undefined_name")
    end

    it "clears and reads back a depth texture" do
      with_gpu do |gpu|
        format = D3D12::Format::D32Float
        depth = gpu.device.create_texture_2d(4, 4, format, flags: D3D12::ResourceFlags::AllowDepthStencil,
          initial_state: D3D12::ResourceStates::DepthWrite, clear_value: D3D12.clear_depth(format, 1.0_f32))
        heap = gpu.device.create_descriptor_heap(D3D12::DescriptorHeapType::Dsv, 1)
        gpu.device.create_depth_stencil_view(depth, heap.cpu_handle(0))
        gpu.run do |list|
          list.clear_depth_stencil_view(heap.cpu_handle(0), D3D12::ClearFlags::Depth, 0.25_f32)
        end
        bytes, _ = gpu.read_texture(depth, D3D12::ResourceStates::DepthWrite)
        IO::ByteFormat::LittleEndian.decode(Float32, bytes[0, 4]).should eq(0.25_f32)
        heap.release
        depth.release
      end
    end

    it "creates texture arrays, cube maps and their shader resource views" do
      with_gpu do |gpu|
        cube = gpu.device.create_texture_2d(4, 4, D3D12::Format::R8G8B8A8Unorm, array_size: 6)
        cube.desc.depth_or_array_size.should eq(6)
        heap = gpu.device.create_descriptor_heap(D3D12::DescriptorHeapType::CbvSrvUav, 2, shader_visible: true)
        view = LibD3D12::ShaderResourceViewUnion.new
        view.texture_cube = LibD3D12::TexCubeSRV.new(most_detailed_mip: 0, mip_levels: 1, resource_min_lod_clamp: 0)
        srv = LibD3D12::ShaderResourceViewDesc.new(format: D3D12::Format::R8G8B8A8Unorm, view_dimension: D3D12::SRVDimension::Texturecube,
          shader_4_component_mapping: LibD3D12::D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING, view: view)
        gpu.device.create_shader_resource_view(cube, heap.cpu_handle(0), srv)
        gpu.device.create_shader_resource_view(cube, heap.cpu_handle(1))
        (heap.gpu_handle(1).ptr - heap.gpu_handle(0).ptr).should eq(heap.increment)
        samplers = gpu.device.create_descriptor_heap(D3D12::DescriptorHeapType::Sampler, 1, shader_visible: true)
        gpu.device.create_sampler(D3D12.sampler(D3D12::Filter::MinMagMipPoint, D3D12::TextureAddressMode::Wrap), samplers.cpu_handle(0))
        [samplers, heap, cube].each(&.release)
      end
    end
  end
{% end %}
