<div align="center">

<h1>ipmedia</h1>

<a href="https://github.com/OpenXiRang/xrspec"><img alt="spec" src="https://img.shields.io/badge/spec-v2.0.0-4C6A92?style=flat-square"></a>
<img alt="layer" src="https://img.shields.io/badge/layer-L4-2E3440?style=flat-square">
<a href="LICENSE-MIT"><img alt="MIT" src="https://img.shields.io/badge/MIT-5E81AC?style=flat-square"></a>
<a href="LICENSE-APACHE"><img alt="Apache-2.0" src="https://img.shields.io/badge/Apache--2.0-6D8CB5?style=flat-square"></a>
<a href="LICENSE-MULAN"><img alt="MulanPSL-2.0" src="https://img.shields.io/badge/MulanPSL--2.0-8FC6D6?style=flat-square"></a>

<sub>Capture · Mix · Display — Audio, display, camera, MIPI, HDMI, and JPEG blocks. (11 packages).</sub>

</div>

<hr>

<h3>Packages</h3>

<div align="center">
<table>
<tr><th align="center" valign="middle"><small><small>Package</small></small></th><th align="center" valign="middle"><small><small>Maturity</small></small></th><th align="center" valign="middle"><small><small>Summary</small></small></th></tr>
<tr><td align="center" valign="middle"><small><small><code>audio</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>I2S controller that clocks a stereo frame out and reads one back, with the word length set at run time.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>blitter</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>2D layer copy, Porter-Duff alpha blend, RGB565/ARGB8888 CSC, and bounds-checked framebuffer rect-fill DMA.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>dsi</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>MIPI DSI video/command packetizer with 24-bit Hamming ECC and CRC-16 over B11 DPhyPpiIfc.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>dvp</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Parallel digital video port (DVP) camera interface with programmable sync polarity, hardware ROI cropping, 32-bit pixel packing and FIFO.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>edp</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>DisplayPort/eDP Transfer Unit micro-packet framer (Mvid/Nvid) and Manchester AUX channel over B11 PipeGroupIfc.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>hda</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Intel HDA controller supporting GCTL reset, STATESTS codec discovery, immediate verb interface, and PCM stream FIFO.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>hdmi</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>HDMI 1.4b TMDS encoder with running disparity, Data Island InfoFrame packetizer, and optional audio stream FIFO.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>isp</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Pipe-and-filter Bayer ISP (dead-pixel median, black-level, gray-world AWB, Malvar 5x5 demosaic, LUT gamma) with CustomIspStage slot.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>jpeg</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Synthesizable 1D/2D fixed-point DCT/IDCT engine with quantizer, RLE token emitter, and optional RGB-to-YCbCr converter.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>lcdc</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>Display controller with programmable RGBHV timing generator, color-bar TPG, hardware OSD overlay box and 8080 MCU bus write FSM.</small></small></td></tr>
<tr><td align="center" valign="middle"><small><small><code>mipi</code></small></small></td><td align="center" valign="middle"><small><small><code>formal</code></small></small></td><td align="center" valign="middle"><small><small>MIPI CSI-2/DSI packet processor with 24-bit Hamming ECC error correction, CRC-16-CCITT verification, and pixel FIFO.</small></small></td></tr>
</table>
</div>

<h3>Verify</h3>

```console
$ ran lint <package>
$ ran test <package>
```

<hr>

<h3>License</h3>

Licensed under [MIT](LICENSE-MIT), [Apache-2.0](LICENSE-APACHE), or [MulanPSL-2.0](LICENSE-MULAN).
