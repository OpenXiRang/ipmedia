# ipmedia

OpenXiRang `L4` 音视频与图像编解码域工作区，收敛 7 个独立可寻址逻辑包（并保留吸收变体的完整 Git 历史）：

- `audio`：多协议音频接口（以 `i2s` 为主干，吸收 `pdm`、`spdif` 变体历史）
- `hda`：高保真音频总线控制器
- `lcdc`：RGBHV / 8080 显示控制器（吸收 `vga` 变体历史）
- `hdmi`：HDMI TMDS 视频发射控制器
- `dvp`：并行相机采集接口控制器
- `mipi`：MIPI CSI/DSI 链路控制器
- `jpeg`：JPEG 图像编解码加速引擎
