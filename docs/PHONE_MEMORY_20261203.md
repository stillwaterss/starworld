# 手机浏览器启动内存修复（2026-12-03）

用户实机：荣耀 HONOR 80，12 GB RAM，点击下载后在读条过程中 Chrome 整页崩溃。未连接实体 Android 手机；不得把桌面触控仿真说成荣耀实机验收。

## 修复依据与范围

1. 原版在手机上也把七个长音乐/环境循环注册成 Godot SAMPLE。音频长度共约 530 秒；压缩下载只有数 MB，但 PCM 解码、WASM 与 Web Audio 的复制会显著放大运行内存。Chrome 基线启动观察到 14 个长 AudioBuffer，累计分配 407,259,392 字节。现在仅手机长音频使用五个复用的 HTMLAudioElement，经现有 Web Audio 音量门输出；短音效继续 SAMPLE。桌面完整保留原 SAMPLE 后端，不能全局改为 Godot STREAM。
2. performance.gd 的手机预热分支此前没有同步到 scripts/adapters/performance_warmup.gdinc，CI apply_web_adapters.py 会覆盖它。已同步发布模板，并把运行脚本和模板都纳入继承检查。手机保留花园与演出材质预热，远景和结尾文字等到实际章节使用。
3. 手机已下载的 gzip 分片写入 CacheStorage 后释放内存，只保留键和长度；引擎消费时逐片解压。缓存恢复最多并行读取两片，避免一次读回整套首包。空间不足或禁用缓存时仍可回退到原内存路径；丢失的缓存分片可重新获取。桌面下载路径保留。

AAC 文件在 site/assets/mobile-audio/，来源是同名现有 OGG：音乐 96 kbps、环境 48 kbps，AAC-LC、44.1 kHz、faststart。七文件总计 4,959,132 字节，按当前天色/位置播放才请求；不会加入首轮游戏包，也不提前下载全部七段。

手机音乐继续跟随天色交叉淡化、音量和静音；新游戏重置夜晚音乐；离开游戏页暂停/静音，返回后恢复，宣传片与游戏不会同时出声。场景读档复用媒体池。终端检测、APK 摇杆与引导、1920 长边清晰画布、电脑鼠标锁定、存档兼容、宣传片与介绍页均保留。

## 本地验证

Windows Chrome，D3D11，Android UA/触控仿真，844×390、DPR 3；冷浏览器上下文，进入首页并实际出声后采样。基线为线上 70df373，新版为本地导出；网络来源不同，启动秒数不能作为速度改善的依据。以下为浏览器进程量级，不代表荣耀 80 的实际 RAM/GPU 数值。

| 项目 | 原版 | 修复后 |
| --- | ---: | ---: |
| Renderer PeakWorkingSet64 | 1,279,209,472 B（1,220 MiB） | 633,733,120 B（604 MiB） |
| 长 AudioBuffer 创建次数 | 14 | 0 |
| 长 AudioBuffer 累计分配 | 407,259,392 B | 0 |
| JS backingStorageSize | 320,742,968 B | 44,505,747 B |

完整触控测试另执行新游戏、开场、跳跃、双指移动/转镜头、取消触摸、快速保存、实际载入、横竖屏与图形恢复；读档后峰值 717,570,048 B（684 MiB），媒体池仍为五个，长 AudioBuffer 仍为零，无脚本错误。原生动作检查 APK_ACTIONS_PASS；网页继承检查 28 项、终端识别 13 项通过。

新增 CI 检查：browser_mobile_audio.cjs 实际播放、开场重置、交叉淡化、静音、切页暂停与恢复；browser_loader_cache.cjs 对冷下载、缓存复用、分片丢失恢复与缓存空间不足逐字节校验。browser_mobile_smoke.cjs 加入实际读档、零长音频分配、缓存释放和进程内存证据。

电脑完整浏览器测试 BROWSER_V17_VERIFIED：开场音乐从零重启、首页/设置/关于返回、行走、地图、中文字体、F5 保存、F9 实际读档并恢复声音，通过且无错误。原生 E:/starworld/game 未修改。正式发布结果与线上清单以 E:/starworld/outputs/mobile_takeover/dec03-release-status.json 为准。
