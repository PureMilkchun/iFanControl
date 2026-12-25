<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/brand-white.png">
    <img src="docs/readme/brand-ink.png" width="420" alt="iFanControl · App 图标与品牌字标">
  </picture>
</p>

<h1 align="center">风扇控制，<br>就在菜单栏。</h1>

<p align="center">看温度、调转速，让 Mac 按你的习惯散热。</p>

<p align="center">
  <strong>Apple Silicon</strong> &nbsp;·&nbsp; macOS 15+ &nbsp;·&nbsp; 免费使用
</p>

<p align="center">
  <a href="https://github.com/PureMilkchun/iFanControl/releases/latest"><strong>下载 PKG</strong></a> &nbsp; / &nbsp;
  <a href="https://ifancontrol.puremilkchun.top">官网</a> &nbsp; / &nbsp;
  <a href="https://github.com/PureMilkchun/iFanControl/releases/tag/v3.0.6">更新说明</a> &nbsp; / &nbsp;
  <a href="README_EN.md">English</a>
</p>

<p align="center"><sub>当前正式版 <strong>3.0.6 · Build 105</strong>　｜　<a href="LICENSE">代码 MIT</a> · <a href="BRAND_ASSETS.md">品牌美术与 App 图标保留权利</a></sub></p>

---

iFanControl 是一款面向带风扇 Apple Silicon Mac 的原生菜单栏应用。自动模式跟随温度曲线，手动模式固定目标转速；温度、RPM 和功率信息抬眼就能看到。

## 从菜单栏开始

切到手动模式，菜单保持展开，直接拖动滑块即可调速。支持连续调节和按档位调节，松手保存后显示绿色勾。自动模式下，灰色滑块随实际转速变化，不能手动拖动。

<p align="center">
  <img src="docs/development/website-3.0.4-image-refresh/menu-3.0.4-zh.webp" width="336" alt="3.0.4 主菜单：手动转速滑块、档位复选框、绿色保存确认和反馈入口">
</p>

## 让转速跟随习惯

拖动五个控制点，或直接输入数值。三套预设随时切换、支持重命名；坐标方向也可以按自己的习惯调整。

<p align="center">
  <img src="docs/readme/curve-zh.webp" width="800" alt="五点风扇曲线编辑器，包含三套预设、数值编辑和坐标方向切换">
</p>

- **信息按需显示**　主菜单的「信息栏展示」提供完整、简洁、迷你、双弧风扇、环形仪表和纯图标六种样式。后三款只占一个图标的位置，悬停可看温度、转速和功率。功率为设备提供的 DC In 总输入估算值，视设备支持。
- **选择温度源**：默认跟随最热传感器，也支持 CPU / GPU 平均温度或指定传感器。
- **高温有兜底**：临界高温时保留最低安全转速，曲线要求的更高转速仍然生效；必要遥测异常时提示并兜底或交还系统。
- **日常使用**：开机自启动、应用内更新、中英文界面，以及菜单内的开发者反馈入口。

<details>
<summary>查看更多界面：信息栏设置与安全兜底</summary>

### 信息栏设置

<p align="center">
  <img src="docs/readme/display-zh.webp" width="680" alt="信息栏展示设置，包含迷你样式预览和上下行内容选择">
</p>

### 安全兜底转速

<p align="center">
  <img src="docs/development/website-3.0.4-image-refresh/safety-3.0.4-zh.webp" width="680" alt="安全兜底转速设置，示例为 3500 RPM；临界温度下保留曲线要求的更高转速">
</p>

截图中的读数和设置为演示数据；可用传感器、转速范围及功率读数取决于设备。

</details>

## 下载与安装

从 [GitHub Releases](https://github.com/PureMilkchun/iFanControl/releases/latest) 或[官网](https://ifancontrol.puremilkchun.top)下载 PKG，无订阅或内购。

1. 如已在运行，先从菜单栏退出 iFanControl，再打开安装包。
2. 按 macOS 安装向导操作，现有设置会保留。
3. 安装完成后，从「应用程序」打开 iFanControl。若系统阻止打开，可在「系统设置 → 隐私与安全性」中选择「仍要打开」。

**适用设备：macOS 15+，带风扇的 Apple Silicon Mac。** 开发者在 Mac mini M4 上长期日常使用；其他机型需在实际设备上确认兼容性。无风扇 Mac（如 MacBook Air）不具备风扇控制能力。macOS 15 为安装门槛，不代表所有机型与系统组合都已完成实机验证。

<details>
<summary>从 2.9.8 或更早版本升级</summary>

先通过旧版应用内更新升到 **2.9.9**，再通过 PKG 更新到当前版本。[旧版升级包](https://ifan-59w.pages.dev/iFanControl-legacy-2.9.9.zip)长期保留。手动使用时，解压后把 `install.sh` 拖入终端并执行。旧更新通道停留在 2.9.9，不会直接提供后续版本。

</details>

## 隐私

匿名用户量统计默认开启，可在「关于/帮助 → 简介」中关闭。应用发送随机匿名 ID、版本、Build，以及心跳事件类型和时间，用于统计活跃情况；请求内容不包含姓名、邮箱、序列号、设备名称、温度或风扇读数。

诊断包由你主动导出并自行决定是否发送，与匿名统计分开。

## 反馈与排查

可使用菜单中的「告诉开发者」，或提交 [GitHub Issue](https://github.com/PureMilkchun/iFanControl/issues)。支持邮箱：[puremilkchun@foxmail.com](mailto:puremilkchun@foxmail.com)。

遇到问题时，在「关于/帮助」中选择「导出诊断包」或「打开日志目录」，并说明 Mac 型号、macOS 版本和复现步骤。

- 诊断包：`~/Desktop/iFanControl-Diagnostics-*.zip`
- 日志：`~/Library/Logs/iFanControl/ifancontrol.log`

## 从源码构建

在 macOS 上安装 Xcode Command Line Tools 和 Swift 工具链后运行：

```bash
git clone https://github.com/PureMilkchun/iFanControl.git
cd iFanControl
python3 scripts/build_app.py
```

脚本使用本机 macOS SDK 和原生构建引擎，生成 `build/iFanControl.app`，不会启动或安装应用。打包与回归工具位于 [packaging/pkg](packaging/pkg/README.md)；Git 和发布约定见 [CONTRIBUTING.md](CONTRIBUTING.md)。

卸载可运行仓库中的 `./uninstall.sh`。

## 代码与品牌授权

**源代码使用 [MIT 许可证](LICENSE)。App 图标、品牌标志、定制字标及品牌美术素材不开源，不包含在 MIT 授权中。** 这些素材在仓库与 README 中的展示不代表授予复用、修改或再分发许可。公开分发衍生应用前，请替换品牌素材或取得维护者授权。具体范围见 [品牌与美术素材声明](BRAND_ASSETS.md)。

感谢 [kentsmc](https://github.com/exelban/kentsmc) 与 [Stats](https://github.com/exelban/stats)。第三方代码、字体及其他素材仍遵循各自的许可证。
