# OpenNoc (Work-in-Progress)

OpenNoC is an open-source network-on-chip implementation following a deflection-routed toroidal topology.

This project builds upon the work done [here](https://github.com/kuladeepsaireddy/OpenNoc).

![Convolution-blurred Peppers](data/outputPeppers.bmp)

At present, an image convolution processing element (PE) has been written as a proof-of-concept workload for the NoC.
Simulation output for 3x3 box blurred Peppers image shown above.
The proof-of-concept has been tested successfully on harware.

## Architecture

The architecture assumes fixed sizes for images (grayscale only), image bit depth, and kernel size.
Images are broken into the configured number of segments (also fixed).

A segment count of 4 in the x-direction, and 4 in the y-direction, would result in 16 segments, for example.
For a 512×512 image, such a 16-segment setup would mean each segment is 128 pixels wide and 128 pixels tall.

![Image segmenting](assets/img_seg.svg)

For a 3x3 kernel, 2-pixel-wide padding is needed around the segment (2 pixels instead of 1 because of the line buffer based convolution implementation).
This makes the actual segment dimensions 132×132 pixels.
Throughout the source code, a "line" or "segment line" usually refers to this 132-pixel-wide line of pixels, not the 512-pixel-wide line.
Padding for border edges is 0s, and from neighboring segments for edges interior to the image.

![Architecture](assets/arch.svg)

The current proof-of-concept performs processing on exactly one image.
In the future, this can be expanded to run in real-time.
The target hardware is a Zynq-7000 SoC (7020 on ZedBoard).

Image data is stored in DDR memory, and accessed through the PS.
The orchestrator contains tables recording each PE's state.

The PS resets the FPGA fabric (PL), and begins waiting for DMA requests.
The state tables in the orchestrator are initialized on reset, marking all PEs as idle.

The dispatcher iterates through all PE addresses, looking up idle state in the state tables.
The next line, indicated by the current PE's segment line counter, is retrieved through DMA and sent to the PE.
The PE's state is subsequently marked as busy.

When an idle PE is encountered and its segment line counter is 0, the PE is assigned a new segment.
The convolution kernel is sent to the PE, and the state table is updated with the new segment number.
The first line of the segment is then dispatched as normal.

A convolution PE has shift register-based line buffers.
The number of segment line buffers each PE holds is equal to the height of the convolution kernel.
When a new convolution kernel is received (indicating a new segment), the line buffers are reset to 0, and the topmost line is set to empty.
When the topmost line is empty, a new line is loaded when available. The cycle of performing convolution and then shifting by one pixel begins.

When the reassembler receives a full line from a PE, the line is written through DMA to DDR memory.
The PE's segment line counter is incremented, or set to 0 if the segment is complete.
The PE's state is then marked as idle.

The orchestrator and PEs split lines into flits, or "chunks" as they are referred to in this repo, for the NoC.
Anything receiving from the NoC has a reorder buffer in case chunks arrive out-of-order.
All senders to the NoC have a chunking buffer that sends a line as chunks.
The configurable chunk width determines the width of the NoC.

The NoC itself is unbuffered, unidirectional, and toroidal.

## Directory structure

The project is under heavy development, and older/unused code hasn't been removed from the project yet.

**App**: Vivado and Vitis projects. `ImgConv` is where the latest work is being done.

**data**: Directory where the testing image for image processing application is located.
The output after processing is also stored in the same directory.

**src**: Contains RTL sources for the NoC, convolution PEs, and testbenches.

Some subfolders have READMEs with more information.

## Getting Started

### Simulation

Simulation of the orchestrator, NoC, and convolution cores can be done with [`conv_tb_noc`](src/Verilog/tb/conv_tb_noc.v).
Use the shell script in the same directory to Verilate the RTL and run simulation.
Modify the testbench following the notes in the comments.

### Implementation

Use `ImgConv` in `App/Vivado` and `App/Vitis`.
