//! Ghostty 配置项文档的简体中文翻译。
//!
//! 这里刻意与 `Config.zig` 解耦：`Config.zig` 保持与上游一字不差，
//! 便于无冲突地跟进上游。`helpgen.zig` 生成 `help_strings` 时会先查
//! 本文件，查不到的字段自动回落到 `Config.zig` 中的英文原文，因此上游
//! 新增配置项不会导致构建失败，只会暂时显示英文。
//!
//! 检查漏翻：python3 tools/check-config-translation.py

pub const @"abnormal-command-exit-runtime" =
    \\运行时长低于该毫秒数时，进程退出被视为异常退出。该配置用于在进程退出过快时显示
    \\错误提示。
    \\
    \\在 Linux 上，这还须配合非零退出码。在 macOS 上则允许任意退出码，因为 shell 进程
    \\是通过 login 命令启动的。
;

pub const @"adjust-box-thickness" =
    \\制表符（box drawing）字符的粗细，以像素或百分比形式调整。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-cell-width" =
    \\以下这些配置用于调整由字体决定的各项度量。取值可以是整数（1、-1 等）或百分比
    \\（20%、-15% 等）。两种情况下，取值都表示在原值基础上的变化量。
    \\
    \\例如取值 `1` 表示把该值增加 1，而不是把它设为字面量 1；取值 `20%` 表示把该值
    \\增加 20%，以此类推。
    \\
    \\这些取值几乎不做校验，因此错误的取值（例如 `-100%`）可能导致终端无法使用。请
    \\谨慎且合理地使用。
    \\
    \\部分取值会被钳制到最小值或最大值，这可能让人误以为某些取值被忽略了。例如许多
    \\`*-thickness` 调整不能低于 1px。
    \\
    \\`adjust-cell-height` 还有一些额外行为需要说明：
    \\
    \\  * 字体会在单元格中垂直居中。
    \\
    \\  * 光标尺寸与字体保持一致，但可通过 `adjust-cursor-height` 单独调整。
    \\
    \\  * Powerline 字形会随单元格高度一同调整，使状态栏之类的元素保持对齐。
;

pub const @"adjust-cursor-height" =
    \\光标高度，以像素或百分比形式调整。目前适用于全部光标类型：竖线、实心矩形和
    \\空心矩形。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-cursor-thickness" =
    \\竖线光标与空心矩形光标的粗细，以像素或百分比形式调整。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-font-baseline" =
    \\从单元格底部到文本基线的距离，以像素或百分比形式调整。
    \\增大该值使基线上移，减小该值使基线下移。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-icon-height" =
    \\Nerd Font 图标最大高度的调整量，以像素或百分比形式给出。
    \\
    \\正值（负值）会增大（减小）图标的最大高度。该调整对各图标的影响未必一致：具体
    \\取决于图标的默认尺寸是否受高度约束，而这又取决于图标与主字体各自的宽高比。
    \\
    \\某些为制表绘图和终端图形设计的图标（例如 Powerline 符号）不受该选项影响。
    \\
    \\参见 `adjust-cell-width` 中关于调整值的说明。
    \\
    \\自 1.2.0 起可用。
;

pub const @"adjust-overline-position" =
    \\从单元格顶部到上划线顶部的距离，以像素或百分比形式调整。
    \\增大该值使上划线下移，减小该值使上划线上移。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-overline-thickness" =
    \\上划线的粗细，以像素或百分比形式调整。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-strikethrough-position" =
    \\从单元格顶部到删除线顶部的距离，以像素或百分比形式调整。
    \\增大该值使删除线下移，减小该值使删除线上移。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-strikethrough-thickness" =
    \\删除线的粗细，以像素或百分比形式调整。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-underline-position" =
    \\从单元格顶部到下划线顶部的距离，以像素或百分比形式调整。
    \\增大该值使下划线下移，减小该值使下划线上移。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"adjust-underline-thickness" =
    \\下划线的粗细，以像素为单位。
    \\参见 `adjust-cell-width` 中关于调整值的说明。
;

pub const @"alpha-blending" =
    \\执行 alpha 混合时使用的色彩空间。
    \\
    \\该配置影响文本以及任何带透明度的图像的外观。此外，自定义着色器接收到的颜色也
    \\处于所配置的色彩空间中。
    \\
    \\在 macOS 上默认值为 `native`，在其他所有平台上默认值为 `linear-corrected`。
    \\
    \\有效值：
    \\
    \\* `native` - 在操作系统的原生色彩空间中执行 alpha 混合。在 macOS 上对应
    \\  Display P3，在 Linux 上为 sRGB。
    \\
    \\* `linear` - 在线性空间中执行 alpha 混合。这可消除文本边缘的变暗瑕疵——在某些
    \\  颜色组合（如红/绿）下该瑕疵非常明显——但会使深色文本显得比正常细得多，浅色
    \\  文本则显得粗得多。该做法有时也称为“伽马校正”。
    \\
    \\* `linear-corrected` - 与 `linear` 相同，但对文本施加了一步校正，使其外观与
    \\  `native` 几乎或完全一致，同时不带任何变暗瑕疵。
    \\
    \\自 1.1.0 起可用。
;

pub const @"app-notifications" =
    \\控制 Ghostty 显示的应用内通知。
    \\
    \\在 Linux（GTK）上，应用内通知以浮层提示（toast）形式呈现，覆盖显示在终端窗口之上，
    \\用于展示并不关键但可能重要的信息。
    \\
    \\可能的通知有：
    \\
    \\  - `clipboard-copy`（默认：true）- 文本复制到剪贴板时显示通知。
    \\  - `config-reload`（默认：true）- 配置重新加载时显示通知。
    \\
    \\要启用某项通知，写出该通知的名称；要禁用某项通知，在名称前加 `no-` 前缀。例如要
    \\禁用 `clipboard-copy`，把该配置设为 `no-clipboard-copy`；要启用它，则设为
    \\`clipboard-copy`。
    \\
    \\多项通知可用逗号分隔，一并启用或禁用。
    \\
    \\取值为 "false" 会禁用全部通知，取值为 "true" 会启用全部通知。
    \\
    \\该配置仅作用于 GTK。
    \\
    \\自 1.1.0 起可用。
;

pub const @"async-backend" =
    \\配置用于异步 IO、事件处理等的底层 API。
    \\
    \\多数用户应保持 `auto`。该取值会自动识别某些 API 不可用的场景（例如某些加固内核上
    \\的 `io_uring`）并回退到其他 API。不过若出于任何原因需要强制指定某个后端，可在此
    \\设置。
    \\
    \\根据多项基准测试，各后端在内存、CPU 和延迟方面没有统计学上的显著差异。后端的选择
    \\更多关乎兼容性与特性。
    \\
    \\可用选项：
    \\
    \\  * `auto` - 根据可用选项自动为该平台选择最佳后端。
    \\  * `epoll` - 使用 `epoll` API
    \\  * `io_uring` - 使用 `io_uring` API
    \\
    \\若所选后端在该平台上不可用，Ghostty 会回退到一个自动选定的可用后端。
    \\
    \\更改该值需要完全重启应用才能生效。
    \\
    \\该配置仅在 Linux 上受支持，因为只有该平台存在多种选择。在 macOS 上始终使用
    \\`kqueue`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"auto-update" =
    \\控制 Ghostty 的自动更新功能。目前仅在 macOS 上受支持，因为 Linux 构建通过并非由
    \\Ghostty 集中管控的包管理器分发。
    \\
    \\检查或下载更新时，除底层协议本身要求的标准网络信息外，不会向本项目发送任何信息。
    \\换句话说：Ghostty 没有在更新流程中额外加入任何追踪。更新流程的做法是下载最新版本
    \\的信息，并在客户端与当前版本比对。
    \\
    \\有效值为：
    \\
    \\ * `off` - 禁用自动更新。
    \\ * `check` - 检查更新并在有可用更新时通知用户，但不自动下载或安装更新。
    \\ * `download` - 检查更新、自动下载更新并通知用户，但不自动安装更新。
    \\
    \\若未设置，则沿用 Sparkle 的默认行为，即遵循标准用户默认设置（`defaults(1)`）中
    \\保存的偏好。
    \\
    \\在运行时更改该值会在短暂延迟后生效。
;

pub const @"auto-update-channel" =
    \\自动更新所使用的发布通道。
    \\
    \\该项的默认值与当前运行的 Ghostty 版本所属的发布通道一致。若下载的是 Ghostty 的
    \\预发布版本，该项会被设为 `tip`，从而接收预发布更新；若下载的是稳定版本，该项会被
    \\设为 `stable`，从而接收稳定版更新。
    \\
    \\有效值为：
    \\
    \\ * `stable` - 打了标签的稳定发布版本，例如 "1.0.0"。
    \\ * `tip` - 由主分支每次提交生成的预发布版本。数千人参与的私有 Beta 测试期间用的
    \\   正是该版本。它总体上稳定，但缺陷很可能多于稳定通道。
    \\
    \\更改该配置需要完全重启 Ghostty 才能生效。
    \\
    \\该配置仅在 macOS 上有效，因为只有 macOS 具备自动更新功能。
;

pub const background =
    \\窗口的背景色。
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
;

pub const @"background-blur" =
    \\当 `background-opacity` 小于 1 时是否对背景进行模糊。
    \\
    \\有效值为：
    \\
    \\  * 表示 *模糊强度* 的非负整数
    \\  * `false`，等价于模糊强度 0
    \\  * `true`，等价于默认模糊强度 20，这一强度可获得较好的模糊效果。更高的模糊强度
    \\    可能引起异常渲染和性能问题。
    \\
    \\在 macOS 26.0 及更高版本上，还可设置一些特殊值以使用 macOS 原生玻璃效果：
    \\
    \\  * `macos-glass-regular` - 带一定不透明度的标准玻璃效果
    \\  * `macos-glass-clear` - 高度透明的玻璃效果
    \\
    \\若设置了上述 macOS 取值，则在非 macOS 平台上等同于 `background-blur = true`。
    \\
    \\在 Linux 上具体的模糊强度会被忽略，任何正整数或 `true` 都会启用背景模糊。在
    \\Wayland 上，Ghostty 使用
    \\[`ext-background-effect-v1`](https://wayland.app/protocols/ext-background-effect-v1)
    \\协议来启用模糊效果，但并非所有合成器都支持该协议。请查阅所用合成器或桌面环境的
    \\文档，了解其模糊支持情况及配置方式。
    \\
    \\在 X11 上，只有在使用 KDE Plasma 的 KWin 合成器时才能启用模糊。
;

pub const @"background-image" =
    \\终端的背景图片。
    \\
    \\取值应为指向 PNG 或 JPEG 文件的路径，其他图片格式尚不支持。
    \\
    \\背景图片目前按终端生效，而非按窗口生效。若大量使用分屏，背景图片会在各个分屏中
    \\重复出现。Ghostty 后续会改进这一点。
    \\
    \\警告：背景图片目前会按终端在显存中各存一份。对于足够大的图片，这可能导致内存
    \\（尤其是显存）占用大幅增加。Ghostty 后续会通过在终端间共享图片纹理来解决该问题。
    \\
    \\自 1.2.0 起可用。
;

pub const @"background-image-fit" =
    \\背景图片的适配方式。
    \\
    \\有效值为：
    \\
    \\ * `contain`
    \\
    \\   保持宽高比，将背景图片缩放到仍能被终端完整容纳的最大尺寸，使整幅图片都可见。
    \\
    \\ * `cover`
    \\
    \\   保持宽高比，将背景图片缩放到能完全覆盖终端的最小尺寸。图片的一条或多条边缘
    \\   可能因此被终端边界裁掉。
    \\
    \\ * `stretch`
    \\
    \\   将背景图片拉伸到终端的完整尺寸，不保持宽高比。
    \\
    \\ * `none`
    \\
    \\   不缩放背景图片。
    \\
    \\默认值为 `contain`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"background-image-opacity" =
    \\背景图片的不透明度。
    \\
    \\该值相对于 `background-opacity` 的取值。
    \\
    \\取值为 `1.0`（默认值）时，背景图片会被叠放在整体背景色之上，随后合成结果再按
    \\`background-opacity` 指定的不透明度进行调整。
    \\
    \\取值小于 `1.0` 时，背景图片会先与整体背景色混合，随后合成结果再按所配置的
    \\`background-opacity` 进行调整。
    \\
    \\取值大于 `1.0` 时，背景图片的不透明度会高于整体背景色。例如所配置的
    \\`background-opacity` 为 `0.5` 且 `background-image-opacity` 设为 `1.5`，
    \\则背景图片的最终不透明度为 `0.5 * 1.5 = 0.75`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"background-image-position" =
    \\背景图片的位置。
    \\
    \\有效值为：
    \\  * `top-left`
    \\  * `top-center`
    \\  * `top-right`
    \\  * `center-left`
    \\  * `center`
    \\  * `center-right`
    \\  * `bottom-left`
    \\  * `bottom-center`
    \\  * `bottom-right`
    \\
    \\默认值为 `center`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"background-image-repeat" =
    \\是否重复平铺背景图片。
    \\
    \\设为 true 时，若背景图片未能完全填满终端区域、周围会留下空白，则该图片会被重复
    \\平铺。
    \\
    \\默认值为 `false`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"background-opacity" =
    \\背景的不透明度（透明度的反面）。取值为 1 表示完全不透明，取值为 0 表示完全透明。
    \\小于 0 或大于 1 的取值会被钳制到最接近的有效值。
    \\
    \\在 macOS 上，终端进入原生全屏时背景不透明度会被禁用。这是因为此时背景会变为灰色，
    \\可能导致其他控件透出，通常并不理想。
    \\
    \\在 macOS 上，更改该配置需要完全重启 Ghostty。
;

pub const @"background-opacity-cells" =
    \\对显式设置了背景色的单元格也应用背景不透明度。
    \\
    \\通常 `background-opacity` 只作用于窗口背景。若某个单元格显式设置了背景色（例如
    \\红色），该背景色会完全不透明。由此带来的一个后果是：Neovim、Tmux 等会重绘终端
    \\背景色的程序可能不遵循 `background-opacity`（这是设计使然）。
    \\
    \\设为 `true` 后，无论单元格是否显式设置了背景色，`background-opacity` 都会应用于
    \\所有单元格。
    \\
    \\自 1.2.0 起可用。
;

pub const @"bell-audio-path" =
    \\若已启用 `audio` 响铃特性，该项为音频文件的路径。若路径不是绝对路径，则相对于引用
    \\它的那份配置文件所在目录；若作为命令行标志使用，则相对于当前工作目录。路径可以用
    \\`~/` 前缀引用用户主目录。
    \\
    \\在 GTK 上自 1.2.0 起可用，在 macOS 上自 1.3.0 起可用。
;

pub const @"bell-audio-volume" =
    \\若已启用 `audio` 响铃特性，该项为播放该音频文件的音量（相对于系统音量）。取值为
    \\0.0（静音）到 1.0（尽可能大声）之间的浮点数，默认值为 0.5。
    \\
    \\在 GTK 上自 1.2.0 起可用，在 macOS 上自 1.3.0 起可用。
;

pub const @"bell-features" =
    \\在运行时支持响铃的前提下要启用的响铃特性。并非所有特性在所有运行时上都可用。格式为
    \\以逗号分隔的待启用特性列表。在特性前加 `no-` 前缀表示禁用该特性，省略的特性采用其
    \\默认值。
    \\
    \\有效值为：
    \\
    \\ * `system`
    \\
    \\   请系统通过内置功能提醒用户。其表现可能是视听效果、通知，或完全是别的形式。要改变
    \\   这些效果需修改系统设置，例如 GNOME 中的 “声音 > 提醒声音”，或 KDE Plasma 中的
    \\   “辅助功能 > 系统响铃”。
    \\
    \\   在 macOS 上，该特性会播放系统提示音。
    \\
    \\ * `audio`
    \\
    \\   播放自定义声音。（在 macOS 上自 1.3.0 起可用）
    \\
    \\ * `attention` *（默认启用）*
    \\
    \\   在 Ghostty 未聚焦时请求用户注意，直到它重新获得焦点。在 macOS 上，程序坞中的
    \\   应用图标会跳动一次。在 Linux 上，具体行为取决于桌面环境和/或窗口管理器/合成器：
    \\
    \\   - 在 KDE 上，任务栏中桌面图标的背景会高亮；
    \\
    \\   - 在 GNOME 上，可能收到一条通知，点按后会把 Ghostty 窗口带到焦点；
    \\
    \\   - 在 Sway 上，窗口可能会带上颜色明显不同的边框；
    \\
    \\   - 在其他系统上可能完全没有效果。
    \\
    \\ * `title` *（默认启用）*
    \\
    \\   在被提醒界面的标题前加上响铃 emoji（🔔），直到终端重新聚焦或被交互（例如收到
    \\   键盘输入）为止。
    \\
    \\ * `border`
    \\
    \\   在被提醒界面周围显示边框，直到终端重新聚焦或被交互（例如收到键盘输入）为止。
    \\
    \\   在 GTK 上自 1.2.0 起可用，在 macOS 上自 1.2.1 起可用
    \\
    \\示例：`audio`、`no-audio`、`system`、`no-system`
    \\
    \\自 1.2.0 起可用。
;

pub const @"bold-color" =
    \\修改终端中粗体文本所用的颜色。
    \\
    \\该项可设为具体颜色，格式与 `background` 或 `foreground` 相同（例如 `#RRGGBB`，
    \\也支持其他格式，参见前述文档）。若设为具体颜色，则该颜色始终用作默认的粗体文本
    \\颜色，其余粗体颜色会被设为 `bright`。
    \\
    \\该项也可设为 `bright`，即对粗体文本使用高亮色调色板。例如文本为红色时，粗体会使用
    \\亮红色。终端调色板由 `palette` 设置，也可由终端程序自身通过 OSC 4 等转义序列覆盖。
    \\（自 Ghostty 1.2.0 起，此前的配置 `bold-is-bright` 已废弃，由该用法取代。）
    \\
    \\自 Ghostty 1.2.0 起可用。
;

pub const class =
    \\用于更改应用程序类名（application class）的设置。
    \\
    \\该配置控制 X11 下 `WM_CLASS` 属性的 class 字段（在 X11 环境中运行时）、Wayland
    \\下的 application ID（在 Wayland 环境中运行时），以及 Ghostty 连接 DBus 所用的
    \\总线名称。
    \\
    \\注意，在 `gtk-single-instance=true` 下启动时，各次启动之间更改该值会创建彼此
    \\独立的 Ghostty 新实例。详见该选项的说明。
    \\
    \\更改该值可能导致无法通过 `.desktop` 文件、DBus 激活或 systemd 用户服务启动
    \\Ghostty，因为系统预期 Ghostty 在启动时使用默认的 `class` 连接 DBus。
    \\
    \\类名必须符合 [GTK 文档](https://docs.gtk.org/gio/type_func.Application.id_is_valid.html)
    \\中规定的要求。
    \\
    \\默认值为 `com.mitchellh.ghostty`。
    \\
    \\该配置仅影响 GTK 构建。
;

pub const @"click-repeat-interval" =
    \\两次点按之间的毫秒数阈值，用于判定后一次点按属于重复点按（双击、三击等）还是一次
    \\全新的单击。取值为零时使用平台特定的默认值。macOS 上的默认值由系统设置决定，其他
    \\平台上为 500 毫秒。
;

pub const @"clipboard-codepoint-map" =
    \\将特定 Unicode 码位映射为替换值，在复制文本到剪贴板时生效。
    \\
    \\该配置可在将终端内容复制到剪贴板时，把特定 Unicode 字符替换为其他字符或字符串。
    \\这对于把终端特殊符号转换为兼容性更好的字符、便于粘贴到其他应用中很有用。
    \\
    \\语法与 `font-codepoint-map` 类似：
    \\- 单个码位：`U+1234=U+ABCD` 或 `U+1234=replacement_text`
    \\- 码位范围：`U+1234-U+5678=U+ABCD`
    \\
    \\示例：
    \\- `clipboard-codepoint-map = U+2500=U+002D`（制表符水平线 → 连字符）
    \\- `clipboard-codepoint-map = U+2502=U+007C`（制表符竖线 → 竖线符）
    \\- `clipboard-codepoint-map = U+03A3=SUM`（希腊字母 sigma → "SUM"）
    \\
    \\该配置可重复多次，以指定多组映射。范围重叠时，靠后的条目优先。
    \\
    \\注意：该配置仅作用于文本复制操作，不影响 URL 复制。
;

pub const @"clipboard-paste-bracketed-safe" =
    \\若为 true，括号粘贴被视为安全。默认情况下括号粘贴即被视为安全。“括号”粘贴指在
    \\运行中的程序启用了括号粘贴模式时进行的粘贴（该模式由运行中的程序设置，而非终端
    \\模拟器）。
;

pub const @"clipboard-paste-protection" =
    \\在粘贴看起来不安全的文本前要求确认。这有助于防范“复制粘贴攻击”——用户可能因粘贴
    \\含换行的文本而意外执行了不安全的命令。
;

pub const @"clipboard-read" =
    \\是否允许终端中运行的程序读写系统剪贴板（便于检索：OSC 52）。默认行为是在询问
    \\用户后允许读取剪贴板，并无条件允许写入。
    \\
    \\有效值为：
    \\
    \\  * `ask`
    \\  * `allow`
    \\  * `deny`
;

pub const @"clipboard-trim-trailing-spaces" =
    \\去除复制到剪贴板的数据中的尾随空白。该配置不影响通过 `clipboard-write` 送入剪贴板
    \\的数据，且只作用于含有其他字符的行的尾随空白。完全空白的行始终会被去除空白。
;

pub const @"clipboard-write-limit-bytes" =
    \\终端中运行的程序通过 Kitty 剪贴板协议（OSC 5522）单次写入剪贴板的最大字节数。
    \\该配置不作用于 OSC 52，后者受限于 Ghostty 目前硬编码的转义序列最大长度。
    \\
    \\超出限制的数据会以 `EFBIG` 状态使整次写入失败，丢弃该事务并保持剪贴板不变。
    \\在新的写入开始之前，后续与写入相关的数据包会被忽略。
    \\
    \\写入过程中数据缓存在内存中，因此该限制约束了单次写入能让 Ghostty 分配的内存量。
    \\后续会改进为将大体积写入暂存到磁盘。
    \\
    \\默认值为 64 MiB，即符合规范的实现必须接受的最小值。设为 `unlimited` 可解除限制，
    \\此时写入仅受可用内存约束。取值为 `0` 时拒绝任何非空写入。若要完全禁止剪贴板写入，
    \\应改用 `clipboard-write = deny`。
    \\
    \\该配置可在运行时修改，并作用于修改之后开始的写入。
    \\
    \\自 1.4.0 起可用。
;

pub const command =
    \\要运行的命令，通常是一个 shell。若该值不是绝对路径，会在 `PATH` 中查找。若未
    \\设置，会从系统中查找一个默认值。默认值的查找规则为：
    \\
    \\  * `SHELL` 环境变量
    \\
    \\  * `passwd` 条目（用户信息）
    \\
    \\该值可以包含运行命令时附带的额外参数。若提供了额外参数，命令会通过 `/bin/sh -c`
    \\执行，以便由 shell 完成参数展开。
    \\
    \\若要完全避免 shell 展开，可为命令加上 `direct:` 前缀，例如 `direct:nvim foo`。
    \\这样可以省去绕行 `/bin/sh`，但也不再支持任何 shell 解析，例如含空格的参数、带
    \\`~` 的文件路径、通配符等。（自 1.2.0 起可用）
    \\
    \\也可以显式为命令加上 `shell:` 前缀，强制始终用 shell 包裹该命令。当 Ghostty
    \\自动选择模式的启发式判断出错时，可用它来确保行为符合预期。（自 1.2.0 起可用）
    \\
    \\该命令会用于所有新建的终端界面，即新窗口、新标签页等。若只想在 Ghostty 启动时
    \\创建的第一个终端界面中运行某个命令，请使用 `initial-command` 配置。
    \\
    \\Ghostty 支持常见的 `-e` 标志，用于执行带参数的命令，例如
    \\`ghostty -e fish --with --custom --args`。该标志会设置 `initial-command`
    \\配置，详见该配置的说明。
;

pub const @"command-palette-entry" =
    \\命令面板中的自定义条目。
    \\
    \\每个条目需要标题、对应的动作，以及可选的描述。每个字段都应以字段名、冒号（`:`）
    \\开头，随后是指定的值。动作的语法与快捷键动作完全相同。字段之间的空白会被忽略。
    \\
    \\若需要在值中嵌入逗号或其他特殊字符，请把该值用双引号括起来，它会被当作 Zig 字符串
    \\字面量解析。若需要在值的开头或结尾包含空白，同样可以这样处理。关于字符串字面量的
    \\更多信息，参见 [Zig 文档](https://ziglang.org/documentation/master/#Escape-Sequences)。
    \\注意不支持多行字符串字面量。
    \\
    \\字段名两侧不能使用双引号。
    \\
    \\```ini
    \\command-palette-entry = title:Reset Font Style, action:csi:0m
    \\command-palette-entry = title:Crash on Main Thread,description:Causes a crash on the main (UI) thread.,action:crash:main
    \\command-palette-entry = title:Focus Split: Right,description:"Focus the split to the right, if it exists.",action:goto_split:right
    \\command-palette-entry = title:"Ghostty",description:"Add a little Ghostty to your terminal.",action:"text:\xf0\x9f\x91\xbb"
    \\```
    \\
    \\command-palette-entry 还可指定一些额外的特殊值：
    \\
    \\  * `command-palette-entry=clear` 会清除所有命令条目。警告：这会移除在此之前的
    \\    **全部** 条目，包括默认条目。自 1.4.0 起可用
    \\
    \\默认情况下，命令面板会预置大多数在交互场景中有用、但没有便捷或易记快捷键的动作。
    \\把该项设为空值即可恢复默认条目：
    \\
    \\```ini
    \\command-palette-entry =
    \\```
    \\
    \\自 1.2.0 起可用。
;

pub const @"config-default-files" =
    \\该项为 true 时会加载默认的配置文件路径。目前默认配置文件路径只有 XDG 配置路径
    \\（$XDG_CONFIG_HOME/ghostty/config.ghostty）。
    \\
    \\该项为 false 时不会加载默认配置路径。该设计直接面向从命令行使用 Ghostty 且希望
    \\把外部影响降到最低的场景。
    \\
    \\这是一个仅限命令行的配置。在配置文件中设置该项不会有任何效果——不算错误，但也不会
    \\起作用。该配置只能通过命令行参数设置。
;

pub const @"config-file" =
    \\要读取的额外配置文件。该配置可重复多次以读取多个配置文件，配置文件本身也可以再
    \\加载更多配置文件。路径相对于包含该 `config-file` 指令的文件；若通过命令行参数
    \\指定，则路径相对于当前工作目录。
    \\
    \\在文件路径前加上 ? 字符，可在文件不存在时不报错。若要引入以字面量 ? 开头的文件，
    \\请把文件路径用双引号（"）括起来。
    \\
    \\不允许出现循环引用。若检测到循环，会记录一条错误并忽略该配置文件。
    \\
    \\配置文件在其定义所在的配置之后按定义顺序加载。**这一点非常微妙但十分重要。**
    \\换句话说：配置文件要到整份配置加载完毕之后才会生效。例如下面这份配置：
    \\
    \\```
    \\config-file = "foo"
    \\a = 1
    \\```
    \\
    \\若 "foo" 中包含 `a = 2`，则 `a` 的最终值为 2，因为 `foo` 在配置了嵌套
    \\`config-file` 值的那份配置文件之后加载。
;

pub const @"confirm-close-surface" =
    \\关闭界面前先行确认。
    \\
    \\默认值为 `true`。若设为 `false`，界面会直接关闭而不作任何确认。该项还可设为
    \\`always`，此时无论 shell 集成是否报告有进程在运行，关闭界面时都会要求确认。
;

pub const @"copy-on-select" =
    \\是否自动把选中文本复制到剪贴板。设为 `true` 时优先复制到选区剪贴板，否则复制到
    \\系统剪贴板。
    \\
    \\设为 `clipboard` 时，文本会同时复制到选区剪贴板和系统剪贴板。
    \\
    \\即使该项为 `false`，中键主选区粘贴（参见 `middle-click-action`）默认仍然启用。
    \\其读取的剪贴板遵循该设置：取值为 `true`（或 `false`）时读取选区剪贴板（在没有
    \\选区剪贴板的平台上回退到系统剪贴板）；取值为 `clipboard` 时读取系统剪贴板。
    \\
    \\在 Linux 和 macOS 上默认值为 true。
;

pub const @"cursor-click-to-move" =
    \\允许通过点按提示符文本中的某个位置来移动光标。
    \\
    \\该功能依赖 `OSC 133` 提示符标记。Fish（v4.1+）和 Nu（0.111+）等 shell 原生支持
    \\该标记，其他 shell 可能需要额外配置或启用 Ghostty 的 shell 集成功能。
    \\
    \\依 shell 而定，该功能或是把点按位置转换为一串合成的方向键移动，或是直接向 shell
    \\发送点按事件。两种方式在边界情形下都可能出现意料之外的行为。
;

pub const @"cursor-color" =
    \\光标的颜色。若未设置，会选用默认值。
    \\
    \\直接指定颜色时可用十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
    \\
    \\此外还可使用一些特殊值，使颜色在运行时与其他颜色保持一致：
    \\
    \\  * `cell-foreground` - 与单元格前景色一致。
    \\    （自 1.2.0 起可用）
    \\
    \\  * `cell-background` - 与单元格背景色一致。
    \\    （自 1.2.0 起可用）
;

pub const @"cursor-opacity" =
    \\光标的不透明度（透明度的反面）。取值为 1 表示完全不透明，取值为 0 表示完全透明。
    \\小于 0 或大于 1 的取值会被钳制到最接近的有效值。注意，0.3 这类足够小的取值可能
    \\使光标实际不可见，导致难以找到光标。
;

pub const @"cursor-style" =
    \\光标的样式。该配置设定的是默认样式，运行中的程序仍可通过转义序列（例如 `CSI q`）
    \\显式请求某种光标样式，shell 配置也常会请求特定的光标样式。
    \\
    \\注意，无论该配置为何，shell 集成都会在提示符处自动把光标设为竖线。要禁用该行为，
    \\可指定 `shell-integration-features = no-cursor`，或完全禁用 shell 集成。
    \\
    \\有效值为：
    \\
    \\  * `block`
    \\  * `bar`
    \\  * `underline`
    \\  * `block_hollow`
;

pub const @"cursor-style-blink" =
    \\设置光标默认的闪烁状态。这只是默认状态，运行中的程序可通过 `DECSCUSR`（`CSI q`）
    \\覆盖光标样式。
    \\
    \\若未设置该项，光标默认闪烁。注意，如下文所述，这与取值为 “true” 并不相同。
    \\
    \\若该项完全未设置（`null`），Ghostty 会遵循 DEC 模式 12（AT&T 光标闪烁）作为
    \\开关闪烁的另一种方式。若该项被设为 null 以外的任何取值，DEC 模式 12 会被忽略，
    \\但 `DECSCUSR` 仍然有效。
    \\
    \\有效值为：
    \\
    \\  * ` `（留空）
    \\  * `true`
    \\  * `false`
;

pub const @"cursor-text" =
    \\光标下方文本的颜色。若未设置，会选用默认值。
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
    \\自 1.2.0 版本起，还可设为 `cell-foreground` 以匹配单元格前景色，或设为
    \\`cell-background` 以匹配单元格背景色。
;

pub const @"custom-shader" =
    \\在默认着色器之后运行的自定义着色器。取值为指向 GLSL 语法着色器的文件路径，各平台
    \\通用。
    \\
    \\警告：无效的着色器可能让 Ghostty 无法使用，例如导致窗口完全变黑。若出现这种情况，
    \\可取消该配置以禁用着色器。
    \\
    \\自定义着色器支持基于 Shadertoy 着色器并与之兼容。着色器应定义 `mainImage` 函数，
    \\可用的 uniform 大体与 Shadertoy 一致，另有一些注意事项和 Ghostty 特有的扩展。
    \\
    \\着色器可用的 uniform 如下：
    \\
    \\ * `sampler2D iChannel0` - 输入纹理。
    \\
    \\   该纹理包含当前的终端画面。若指定了多个自定义着色器，前一个着色器的输出会写入
    \\   该纹理，从而可以叠加多种效果。
    \\
    \\ * `vec3 iResolution` - 输出纹理尺寸，`[width, height, 1]`（单位为像素）。
    \\
    \\ * `float iTime` - 自渲染第一帧起经过的秒数。
    \\
    \\ * `float iTimeDelta` - 自渲染上一帧起经过的秒数。
    \\
    \\ * `float iFrameRate` - 平均帧率。（目前不支持）
    \\
    \\ * `int iFrame` - 迄今已渲染的帧数。
    \\
    \\ * `float iChannelTime[4]` - 视频或声音输入的当前时间。（不适用）
    \\
    \\ * `vec3 iChannelResolution[4]` - 4 个输入采样器的分辨率。
    \\
    \\   目前只存在 `iChannel0`，且 `iChannelResolution[0]` 与 `iResolution` 相同。
    \\
    \\ * `vec4 iMouse` - 鼠标输入信息。（目前不支持）
    \\
    \\ * `vec4 iDate` - 日期/时间信息。（目前不支持）
    \\
    \\ * `float iSampleRate` - 音频采样率。（不适用）
    \\
    \\Ghostty 特有的扩展：
    \\
    \\ * `vec4 iCurrentCursor` - 终端光标信息。
    \\
    \\   - `iCurrentCursor.xy` 是当前光标的 -X、+Y 角点。
    \\   - `iCurrentCursor.zw` 是当前光标的宽度和高度。
    \\
    \\ * `vec4 iPreviousCursor` - 上一个终端光标的信息。
    \\
    \\ * `vec4 iCurrentCursorColor` - 终端光标的颜色。
    \\
    \\ * `vec4 iPreviousCursorColor` - 上一个终端光标的颜色。
    \\
    \\ * `vec4 iCurrentCursorStyle` - 终端光标的样式
    \\
    \\   为各种光标样式定义了便于使用的宏：
    \\
    \\   - `CURSORSTYLE_BLOCK` 或 `0`
    \\   - `CURSORSTYLE_BLOCK_HOLLOW` 或 `1`
    \\   - `CURSORSTYLE_BAR` 或 `2`
    \\   - `CURSORSTYLE_UNDERLINE` 或 `3`
    \\   - `CURSORSTYLE_LOCK` 或 `4`
    \\
    \\ * `vec4 iPreviousCursorStyle` - 上一个终端光标的样式
    \\
    \\ * `vec4 iCursorVisible` - 终端光标的可见性。
    \\
    \\ * `float iTimeCursorChange` - 终端光标变化的时间戳。
    \\
    \\   当终端光标改变位置或颜色时，该值会被设为与 `iTime` uniform 相同的时间，因此可用
    \\   `iTime` 减去它来计算自变化以来经过的时间。
    \\
    \\ * `float iTimeFocus` - 界面上次获得焦点时的时间戳。
    \\
    \\   界面获得焦点时，该值会被设为 `iTime` 的当前值，其机制与 `iTimeCursorChange`
    \\   类似。因此可用 `iTime - iTimeFocus` 计算自获得或失去焦点以来经过的时间。可借此
    \\   实现终端重新获得焦点时重新开始的动画。
    \\
    \\ * `int iFocus` - 界面当前的焦点状态。
    \\
    \\   界面聚焦时为 1.0，未聚焦时为 0.0。着色器可据此识别未聚焦状态，避免因偶发的
    \\   “欺骗性帧”（例如按下修饰键、在未聚焦分屏上悬停链接）带来的大时间差而产生动画
    \\   瑕疵。可用 `iFocus > 0` 判断界面当前是否聚焦。
    \\
    \\ * `vec3 iPalette[256]` - 256 色终端调色板。
    \\
    \\   终端调色板全部 256 种颜色的 RGB 值，归一化到 [0.0, 1.0]。索引 0-15 为 ANSI
    \\   颜色，16-231 为 6x6x6 色立方，232-255 为灰阶颜色。
    \\
    \\ * `vec3 iBackgroundColor` - 终端背景色（RGB）。
    \\
    \\ * `vec3 iForegroundColor` - 终端前景色（RGB）。
    \\
    \\ * `vec3 iCursorColor` - 终端光标颜色（RGB）。
    \\
    \\ * `vec3 iCursorText` - 终端光标处文本的颜色（RGB）。
    \\
    \\ * `vec3 iSelectionBackgroundColor` - 选区背景色（RGB）。
    \\
    \\ * `vec3 iSelectionForegroundColor` - 选区前景色（RGB）。
    \\
    \\若着色器编译失败，该着色器会被忽略。与着色器编译相关的错误不会作为配置错误呈现，
    \\只会出现在日志中，因为着色器编译发生在配置加载之后、在专用渲染线程上。若要交互式
    \\开发着色器，可使用 [shadertoy.com](https://shadertoy.com)。
    \\
    \\该配置可重复多次以加载多个着色器，着色器会按指定顺序运行。
    \\
    \\该配置可在运行时更改，并作用于所有已打开的终端。
;

pub const @"custom-shader-animation" =
    \\若为 `true`（默认值），使用自定义着色器时聚焦的终端界面会运行一个动画循环。这会
    \\略微增加 CPU 占用（通常不到 10%），但可让着色器产生动画效果。该循环仅在存在自定义
    \\着色器且终端处于聚焦状态时运行。
    \\
    \\若设为 `false`，终端与自定义着色器只在终端有更新时才渲染。这样效率更高，但着色器
    \\不会产生动画。
    \\
    \\该项还可设为 `always`，此时无论终端是否聚焦都会始终运行动画循环。该循环仍然只在
    \\使用自定义着色器时运行。注意这会使每个终端界面占用更多 CPU，具体开销取决于着色器
    \\和终端的使用方式，可能相当可观。
    \\
    \\该配置可在运行时更改，并作用于所有已打开的终端。
;

pub const @"desktop-notifications" =
    \\若为 `true`（默认值），终端中运行的程序可通过 OSC 9 或 OSC 777 等转义序列显示桌面
    \\通知。
;

pub const @"drag-handle" =
    \\控制何时在分屏上显示拖拽手柄，以便用鼠标重新排布分屏。
    \\
    \\有效值：
    \\
    \\ - `always`
    \\
    \\   始终显示拖拽手柄，即使只有一个分屏。
    \\
    \\ - `auto` *（默认值）*
    \\
    \\   自动显示与隐藏拖拽手柄。
    \\
    \\   在 Linux 上，仅当存在两个或更多分屏时才显示手柄。
    \\
    \\   在 macOS 上，仅当处于 **全屏** 模式且只有一个分屏时才隐藏手柄，其余情况下
    \\   指针悬停时会显示。
    \\
    \\ - `never`
    \\
    \\   从不显示拖拽手柄。此时无法用鼠标重新排布分屏。
    \\
    \\自 1.4.0 起可用。
;

pub const @"enquiry-response" =
    \\收到所运行命令发来的 `ENQ`（`0x05`）时要回送的字符串。若未设置，默认为空字符串。
;

pub const env =
    \\传递给终端界面中所启动命令的额外环境变量。格式为 `env=KEY=VALUE`。
    \\
    \\`env = foo=bar`
    \\`env = bar=baz`
    \\
    \\将 `env` 设为空字符串会把整个映射重置为默认值（空）。
    \\
    \\`env =`
    \\
    \\将某个键设为空字符串会把该键及其对应值从映射中移除。
    \\
    \\`env = foo=bar`
    \\`env = foo=`
    \\
    \\结果是 `foo` 不会被传递给所启动的命令。
    \\
    \\对同一个键多次赋值会覆盖此前的条目。
    \\
    \\`env = foo=bar`
    \\`env = foo=baz`
    \\
    \\结果是传递给所启动命令的是 `foo=baz`。
    \\
    \\这些环境变量会覆盖 Ghostty 已设置的同名环境变量。例如若设置了
    \\`GHOSTTY_RESOURCES_DIR`，则此处设置的值会覆盖 Ghostty 通常自动注入的值。
    \\
    \\这些环境变量 _不会_ 传递给 Ghostty 为其他目的运行的命令，例如用于在浏览器中打开
    \\URL 的 `open` 或 `xdg-open`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"faint-opacity" =
    \\弱化（faint）文本的不透明度（透明度的反面）。取值为 1 表示完全不透明，取值为 0
    \\表示完全透明。小于 0 或大于 1 的取值会被钳制到最接近的有效值。
    \\
    \\自 Ghostty 1.2.0 起可用。
;

pub const @"focus-follows-mouse" =
    \\若为 true，在存在多个分屏窗格时，鼠标所在的窗格即为聚焦窗格。该配置只作用于当前
    \\聚焦的窗口，例如把鼠标移到未聚焦窗口中的某个分屏上，并不会聚焦该分屏，也不会把
    \\窗口置于前台。
    \\
    \\默认值为 false。
;

pub const @"font-codepoint-map" =
    \\强制将某个或某段范围的 Unicode 码位映射到指定的具名字体。当需要支持特殊符号，
    \\或希望使用在特定字体下渲染效果更好的字形时，该配置很有用。
    \\
    \\语法为 `codepoint=fontname`，其中 `codepoint` 是单个码位或一段范围。码位必须
    \\写成完整的 Unicode 十六进制值，例如 `U+ABCD`；码位范围写作 `U+ABCD-U+DEFG`。
    \\同一字体可用逗号分隔多个范围，例如 `U+ABCD-U+DEFG,U+1234-U+5678=fontname`。
    \\字体名与 `font-family` 所用的取值相同。
    \\
    \\该配置可重复多次，以指定多组码位映射。
    \\
    \\在运行时更改该配置只会影响新建的终端，即新窗口、新标签页等。
;

pub const @"font-family" =
    \\要使用的字体族。
    \\
    \\可以用以下命令生成有效取值的列表：
    \\
    \\    ghostty +list-fonts
    \\
    \\该配置可重复多次，用于指定主字体缺少所需码位时的备选回退字体。这在处理多语言、
    \\符号字体等场景下尤为有用。
    \\
    \\关于 emoji 的说明：在 macOS 上 Ghostty 默认始终使用 Apple Color Emoji，
    \\在 Linux 上则始终使用 Noto Emoji。若要改变该行为，可在此指定一个包含 emoji
    \\字形的字体族。
    \\
    \\各具体样式（粗体、斜体、粗斜体）无需显式设置。若某个样式未设置，Ghostty 会
    \\在常规样式（font-family）中查找对应的样式变体；若找不到样式变体，则使用常规
    \\样式。这样可避免仅为获得粗体之类的样式而回退到另一个字体族。即使显式为某个
    \\样式指定了字体族，该规则同样适用：例如设置了 `font-family-bold = FooBar`
    \\但找不到 “FooBar”，Ghostty 会在粗体样式下使用 `font-family` 所设置的字体。
    \\
    \\最后，不受支持的样式可能会被合成。例如某字体没有斜体样式且未指定替代的斜体
    \\字体时，Ghostty 会对常规样式施加倾斜来合成斜体。若要禁用这些合成样式，可使用
    \\下文说明的 `font-style` 系列配置。
    \\
    \\使用 `font-style` 系列配置可以完全禁用某个样式。详见 `font-style` 的说明。
    \\
    \\若希望覆盖此前设置的值而非追加回退字体，可将取值指定为 `""`（空字符串）以重置
    \\列表，然后再设置新值。例如：
    \\
    \\    font-family = ""
    \\    font-family = "My Favorite Font"
    \\
    \\以 CLI 参数形式设置其中任意一项时，会自动清除配置文件中已设置的值，因此无需在
    \\设置新值前先指定 `--font-family=""`。只有在配置文件中需要清除此前配置文件设置的
    \\值，或在 CLI 上需要清除 CLI 上设置的值时，才需要显式指定。
;

pub const @"font-feature" =
    \\应用字体特性。要启用多个字体特性，可重复该配置多次，或使用逗号分隔的特性设置
    \\列表。
    \\
    \\特性设置的语法如下，其中 `feat` 表示一个特性：
    \\
    \\  * 启用特性可写作 `feat`、`+feat`、`feat on`、`feat=1`。
    \\  * 禁用特性可写作 `-feat`、`feat off`、`feat=0`。
    \\  * 设置特性取值可写作 `feat=2`、`feat = 3`、`feat 4`。
    \\  * 特性名可用引号包裹，因此该配置在语法上与 CSS 的 `font-feature-settings`
    \\    属性兼容。
    \\
    \\语法较为宽松，但无效的设置会被静默忽略。
    \\
    \\字体特性会应用于 Ghostty 渲染的所有字体。后续增强会支持针对特定字形集设置。
    \\
    \\要禁用编程连字，请使用 `-calt`，这是编程连字的常用特性名。要了解字体具备哪些
    \\特性及其作用，可使用 [fontdrop.info](https://fontdrop.info) 之类的字体检查工具。
    \\
    \\要大体上禁用多数连字，请使用 `-calt, -liga, -dlig`。
;

pub const @"font-shaping-break" =
    \\将字体整形拆分为多个 run 的断点位置。
    \\
    \\“run” 指一段被整体整形的连续文本。“整形”是把文本（码位）转换为字形（可渲染字符）
    \\的过程，连字等效果正是由此形成。例如某编程字体会把 "!=" 合成为单个字形，那么它
    \\必须在同一个 run 中看到相邻的 "!" 与 "="。当 run 被拆断时，两侧文本会被分别整形。
    \\沿用上例，若 "!" 位于某个 run 的末尾而 "=" 位于下一个 run 的开头，连字便不会形成。
    \\
    \\Ghostty 会在某些位置拆断 run，以提升可读性或易用性。例如 Ghostty 默认会在光标
    \\所在处拆断 run，使文本编辑时能看到单个字符而非连字。该配置用于调整这一行为。
    \\
    \\用逗号组合多个取值可同时设置多个选项。在选项前加 "no-" 前缀表示禁用。启用与禁用
    \\可以同时进行。
    \\
    \\可用选项：
    \\
    \\  * `cursor` - 在光标处拆断 run。
    \\
    \\自 1.2.0 起可用。
;

pub const @"font-size" =
    \\以磅为单位的字号。该值可以不是整数，实际会选取最接近的整数像素尺寸。若使用
    \\高 DPI 显示器且 1pt = 2px，则可通过指定半磅值得到奇数像素尺寸。
    \\
    \\例如：13.5pt @ 2px/pt = 27px
    \\
    \\在运行时更改该配置，只会影响未曾手动调整过字号的现有终端（例如未放大或缩小过
    \\字号的终端）。手动调整过字号的终端会保留其手动调整后的尺寸。除此之外，现有终端
    \\的字号会在重新加载配置时更新。
    \\
    \\在使用 GTK 的 Linux 上，字号会同时按显示器整体缩放系数和文本专用缩放系数进行
    \\缩放，这些系数通常由桌面环境管理（例如 GNOME 的显示缩放与大号文本设置）。
;

pub const @"font-style" =
    \\为各类终端字体样式指定所用的具名字体样式。查找依据是字体自身声明的样式字符串，
    \\例如 “Iosevka Heavy” 的样式为 “Heavy”。
    \\
    \\这些字段也可用于完全禁用某个字体样式：若将下列配置的值设为字面量 `false`，
    \\该字体样式即被禁用。当终端中运行的程序请求一个已禁用的字体样式时，将改用常规
    \\字体样式。
    \\
    \\只有在对应的 font-family 也已指定时，这些设置才有效。若未指定 font-family，
    \\则 font-style 会被忽略，除非是用于禁用该字体样式。
;

pub const @"font-synthetic-style" =
    \\控制当所指定的 font-family 中不存在所请求的样式时，Ghostty 是否合成该样式。
    \\
    \\Ghostty 可以在字体缺少特定样式时合成粗体、斜体和粗斜体。粗体通过为字形描绘
    \\不同粗细的轮廓实现，斜体通过对字形施加倾斜实现，粗斜体则同时应用两者。
    \\
    \\合成样式并不完美，通常不如字体原生具备的样式美观，但可以在字体缺少该样式时
    \\提供带样式的文本。
    \\
    \\将其设为 "false" 或 "true" 可完全禁用或启用合成样式。也可以用 "no-bold"、
    \\"no-italic" 和 "no-bold-italic" 禁用特定样式，多个样式之间用逗号分隔，
    \\例如 "no-bold,no-italic"。
    \\
    \\可用的样式键为：`bold`、`italic`、`bold-italic`。
    \\
    \\若合成样式被禁用，则在所请求的样式不可用时改用常规样式。若字体本身具备所请求的
    \\样式，则直接使用该字体，因为此时样式并非合成而来。
    \\
    \\警告：一个常见错误是禁用了 `bold` 或 `italic` 却未禁用 `bold-italic`。
    \\仅禁用 `bold` 或 `italic` 并不会禁用 `bold-italic` 样式中的任何一部分。
    \\若要禁用 `bold-italic`，必须显式禁用它，且无法只禁用其中一部分。
    \\
    \\默认启用合成样式。
;

pub const @"font-thicken" =
    \\在受支持时以更粗的笔画绘制字体。
    \\目前仅在 macOS 上受支持。
;

pub const @"font-thicken-strength" =
    \\启用 `font-thicken` 时的加粗强度。
    \\
    \\有效值为 `0` 到 `255` 之间的整数。`0` 并不表示 *不* 加粗，而是表示可用的最轻
    \\加粗程度。
    \\
    \\当 `font-thicken` 设为 `false` 时该配置无效。
    \\
    \\目前仅在 macOS 上受支持。
;

pub const @"font-variation" =
    \\可重复的配置，用于为可变字体设置一个或多个字体变体值。可变字体是单个字体文件，
    \\文件名通常以 `-VF.ttf` 或 `-VF.otf` 结尾，其中包含一个或多个可配置的轴，用于
    \\控制字重、倾斜等属性。并非所有字体都支持变体，只有明确声明为可变字体的字体
    \\才有效。
    \\
    \\格式为 `id=value`，其中 `id` 是轴标识符。轴标识符始终是 4 个字符的字符串，
    \\例如 `wght`。要获取受支持的轴列表，请查阅字体文档或使用字体检查工具。
    \\
    \\无效的标识符和取值通常会被忽略。例如某字体只支持 100 到 700 的字重，设置
    \\`wght=800` 不会产生任何效果（也不会被钳制到 700）。必须查阅字体文档以了解
    \\其支持的取值范围。
    \\
    \\常见的轴有：`wght`（字重）、`slnt`（倾斜）、`ital`（斜体）、`opsz`（视觉尺寸）、
    \\`wdth`（宽度）、`GRAD`（梯度）等。
;

pub const foreground =
    \\窗口的前景色。
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
;

pub const @"freetype-load-flags" =
    \\要启用的 FreeType 加载标志。格式为以逗号分隔的标志列表。在标志前加 `no-` 前缀
    \\表示禁用该标志。省略的标志采用其默认值，因此不需要的标志必须显式禁用。也可以用
    \\`true` 或 `false` 一次性开启或关闭全部标志。
    \\
    \\该配置只对使用 FreeType 的 Ghostty 构建生效，通常仅限 Linux 构建。macOS 使用
    \\CoreText，没有与之对应的配置。
    \\
    \\可用标志：
    \\
    \\  * `hinting` - 启用或禁用微调（hinting）。默认启用。
    \\
    \\  * `force-autohint` - 始终使用 FreeType 的自动微调器，而非字体自带的微调器。
    \\    默认禁用。
    \\
    \\  * `monochrome` - 指示渲染器使用 1 位单色渲染。这会禁用抗锯齿，除非使用点阵
    \\    字体，否则效果通常不佳。默认禁用。
    \\
    \\  * `autohint` - 启用 FreeType 自动微调器。默认启用。
    \\
    \\  * `light` - 使用轻度微调风格，更好地保留字形形状。这是 GTK 应用中最常见的
    \\    设置，因此也是 Ghostty 的默认值。若启用了 `monochrome`，该标志无效。
    \\    默认启用。
    \\
    \\示例：`hinting`、`no-hinting`、`force-autohint`、`no-force-autohint`
;

pub const fullscreen =
    \\新建窗口时以全屏启动。该设置作用于新建窗口，不作用于标签页、分屏等。不过它会作用
    \\于所有新建窗口，而不只是第一个。
    \\
    \\允许的取值为：
    \\
    \\  * `false` - 不以全屏启动（默认值）
    \\  * `true` - 以原生全屏启动
    \\  * `non-native` -（仅 macOS）以非原生全屏启动并隐藏菜单栏。由于不使用动画，
    \\    该方式比原生全屏更快。在非 macOS 平台上其行为与 `true` 相同。
    \\  * `non-native-visible-menu` -（仅 macOS）以非原生全屏启动并保持菜单栏可见。
    \\    在非 macOS 平台上其行为与 `true` 相同。
    \\  * `non-native-padded-notch` -（仅 macOS）以非原生全屏启动并隐藏菜单栏，同时为
    \\    带刘海的设备预留内边距。在非 macOS 平台上其行为与 `true` 相同。
    \\
    \\重要提示：标签页在非原生全屏模式下无法使用。非原生全屏会移除标题栏，而 macOS
    \\原生标签页需要标题栏。若要使用标签页，请改用 `true`（原生全屏）。
    \\
    \\在 macOS 上，若 `window-decoration` 设为 `false`，则 `true`（原生全屏）无效，
    \\因为 macOS 的原生全屏需要窗口装饰。
;

pub const @"grapheme-width-method" =
    \\计算字素簇单元格宽度所用的方法。默认值为 `unicode`，即依据 Unicode 标准判定
    \\字素宽度。这样能得到正确的字素宽度，但对于使用 `wcswidth` 等旧式方法的程序
    \\（例如某些 shell），可能出现光标错位问题。
    \\
    \\有效值为：
    \\
    \\* `legacy` - 使用 wcswidth 之类的旧式方法判定字素宽度。这样与旧式程序的兼容性
    \\  最好，但对肤色 emoji、非英文字符等特定字素可能得到错误的宽度。
    \\
    \\  之所以称为 “legacy” 而非更具体的名称，是因为其行为未作定义，我们希望保留
    \\  修改它的余地。例如现在或将来我们未必使用 libc 的 `wcswidth`。
    \\
    \\* `unicode` - 依据 Unicode 标准判定字素宽度。
    \\
    \\若运行中的程序显式启用了终端模式 2027，则无论该配置为何都会强制使用 `unicode`
    \\宽度；当模式 2027 被重置后，该配置重新生效。
    \\
    \\该配置可在运行时更改，但不影响现有终端，只有新建终端会使用新配置。
;

pub const @"gtk-custom-css" =
    \\要加载的自定义 CSS 文件。
    \\
    \\GTK CSS 文档见以下链接：
    \\
    \\  * https://docs.gtk.org/gtk4/css-overview.html - GTK CSS 概览。
    \\  * https://docs.gtk.org/gtk4/css-properties.html - 受支持 CSS 属性的完整列表。
    \\
    \\用 `env GTK_DEBUG=interactive ghostty` 启动 Ghostty，即可通过 GTK Inspector 实时
    \\调整 Ghostty 的 CSS。CSS 文件中的错误也会在启动 Ghostty 的那个终端里报告。关于
    \\GTK Inspector 的更多信息，参见
    \\https://developer.gnome.org/documentation/tools/inspector.html。
    \\
    \\该配置可重复多次以加载多个文件。在文件路径前加上 ? 字符，可在文件不存在时不报错。
    \\若要引入以字面量 ? 开头的文件，请把文件路径用双引号（"）括起来。
    \\单个样式表的文件大小上限为 5MiB。
    \\
    \\自 1.1.0 起可用。
;

pub const @"gtk-horizontal-tab-scroll" =
    \\若为 `true`（默认值），在触控板上双指水平滚动可切换标签页。向左滚动切到下一个标签
    \\页，向右滚动切到上一个标签页。设为 `false` 可禁用该行为。
    \\
    \\自 1.4.0 起可用。
;

pub const @"gtk-opengl-debug" =
    \\启用或禁用 GTK 的 OpenGL 调试日志。调试构建的默认值为 `true`，其他构建为 `false`。
    \\
    \\自 1.1.0 起可用。
;

pub const @"gtk-quick-terminal-layer" =
    \\快速终端窗口所处的层级。层级越高，快速终端可能遮挡的窗口越多。
    \\
    \\有效值为：
    \\
    \\ * `overlay`
    \\
    \\   快速终端显示在所有窗口之前。
    \\
    \\ * `top`（默认值）
    \\
    \\   快速终端显示在普通窗口之前，但位于锁屏等全屏浮层之后。
    \\
    \\ * `bottom`
    \\
    \\   快速终端显示在普通窗口之后，但位于壁纸及背景层其他窗口之前。
    \\
    \\ * `background`
    \\
    \\   快速终端显示在所有窗口之后。
    \\
    \\仅限 GTK Wayland。
    \\
    \\自 1.2.0 起可用。
;

pub const @"gtk-quick-terminal-namespace" =
    \\快速终端窗口的命名空间。
    \\
    \\这是一个标识符，供 Wayland 合成器和/或脚本用于判定层表面（layer surface）的类型，
    \\并可据此施加特定效果。
    \\
    \\仅限 GTK Wayland。
    \\
    \\自 1.2.0 起可用。
;

pub const @"gtk-single-instance" =
    \\若为 `true`，Ghostty GTK 应用以单实例模式运行：若已有进程在运行，则每次启动新的
    \\`ghostty` 进程都会打开一个新窗口。
    \\
    \\若为 `false`，每个新的 ghostty 进程都会启动一个独立的应用。
    \\
    \\若为 `detect`，Ghostty 默认按 true（单实例）处理，但下列任一场景成立时除外：
    \\
    \\1. TERM_PROGRAM 环境变量为非空值。此时认为 Ghostty 是从图形终端会话中启动的，
    \\用户希望得到一个独立实例。
    \\
    \\2. 存在任何命令行参数。此时认为用户在传入自定义的 Ghostty 配置。单实例模式会沿用
    \\启动时的配置，因此必须禁用单实例才能加载新配置。
    \\
    \\若上述任一场景产生了误判，可显式把该配置设为所需的行为。
    \\
    \\1.2 之前的选项 `desktop` 已废弃，请改用 `detect`。
    \\
    \\默认值为 `detect`。
    \\
    \\注意，Ghostty 的调试构建使用独立的单实例 ID，因此可以在不与发布构建冲突的情况下
    \\测试单实例行为。
;

pub const @"gtk-tabs-inverted" =
    \\若为 true，每个标签页的关闭按钮显示在标签页的起始端（从左到右书写的语言中即左侧），
    \\标签页图标显示在末端。该配置同时作用于标签栏与标签页预览。仅适用于 GTK。
    \\
    \\自 1.4.0 起可用。
;

pub const @"gtk-tabs-location" =
    \\决定 GTK 标签栏吸附在屏幕的哪一侧。支持 top、bottom 和 hidden，默认值为 top。
    \\
    \\设为 `hidden` 时，标题栏中会出现一个显示标签页数量的按钮，可用它打开标签页总览以
    \\查看各标签页。此外，若窗口没有标题栏，可把 `toggle_tab_overview` 动作绑定到快捷键，
    \\也可以直接用快捷键切换标签页。
;

pub const @"gtk-titlebar" =
    \\启用后会显示完整的 GTK 标题栏，而非窗口管理器的简易标题栏。该选项的具体表现因窗口
    \\管理器而异。
    \\
    \\当 `window-decoration` 为 none 时，或在 macOS 下运行时，该选项无效。
;

pub const @"gtk-titlebar-hide-when-maximized" =
    \\若为 `true`，窗口最大化时隐藏标题栏，取消最大化时重新显示。仅限 GTK。
    \\
    \\自 1.1.0 起可用。
;

pub const @"gtk-titlebar-style" =
    \\GTK 标题栏的样式。可用取值为 `native` 和 `tabs`。
    \\
    \\`native` 标题栏样式是传统标题栏，含标题、若干按钮和窗口控件。若窗口中打开了多个
    \\标签页，标题栏下方会另外出现一条标签栏。
    \\
    \\`tabs` 标题栏把标签栏与传统标题栏合二为一。使用多标签页时可节省屏幕纵向空间。
    \\`tabs` 标题栏的一个限制是不能再通过标题拖动标题栏（因为它们现在是标签页标题），
    \\但可以用 `tabs` 标题栏的其他区域拖动窗口。
    \\
    \\默认样式为 `native`。
;

pub const @"gtk-toolbar-style" =
    \\决定顶部与底部标签栏的外观。
    \\
    \\有效值为：
    \\
    \\ * `flat` - 顶部与底部栏与终端窗口齐平。
    \\ * `raised` - 顶部与底部栏在终端区域上投下阴影。
    \\ * `raised-border` - 与 `raised` 类似，但阴影替换为更含蓄的边框。
;

pub const @"gtk-wide-tabs" =
    \\若为 `true`（默认值），Ghostty GTK 标签页会采用“宽”样式。宽标签页是新的典型
    \\GNOME 风格，标签页会填满可用空间。若设为 `false`，标签页只占用所需空间，即旧样式。
;

pub const @"image-storage-limit" =
    \\每个终端屏幕可用于图像数据（例如 Kitty 图像协议）的总字节数。最大值为
    \\4,294,967,295（4GiB），默认值为 320MB。若设为零，则所有图像协议都会被禁用。
    \\
    \\主屏幕与备用屏幕各自独立计算该值，因此每个界面的实际上限是该值的两倍。
;

pub const @"initial-command" =
    \\与 “command” 相同，但只作用于 Ghostty 启动时创建的第一个终端界面。后续创建的
    \\终端界面会使用 `command` 配置。
    \\
    \\第一个终端界面创建（或关闭）之后，没有办法再自动运行该初始命令。因此在运行时
    \\设置该项虽然有效，但只有在下一个终端界面恰好是有史以来第一个被创建时才会生效。
    \\
    \\若使用 `ghostty` 命令行工具，还有一个直接带参数设置该项的快捷方式：使用 `-e`
    \\标志，例如 `ghostty -e fish --with --custom --args`。`-e` 标志还会自动强制
    \\另外几项行为：
    \\
    \\  * 禁用 shell 展开，因为输入内容预期已由上游完成 shell 展开（例如由用于输入
    \\    `ghostty -e` 命令的那个 shell 完成）。
    \\
    \\  * `gtk-single-instance=false` - 确保启动一个新实例并使命令行参数生效。
    \\
    \\  * `quit-after-last-window-closed=true` - 确保命令退出时 Ghostty 进程随之退出。
    \\    此外 `quit-after-last-window-closed-delay` 会被取消设置。
    \\
    \\  * `shell-integration=detect`（若原值不是 `none`）- 避免把配置的 shell 集成
    \\    强行注入命令的环境。使用 `-e` 时执行的很可能并非 shell，强制 shell 集成
    \\    很可能引发问题（例如把命令包进 shell、设置环境变量等）。这是一项防止意外
    \\    行为的安全措施。若希望对 `-e` 执行的命令启用 shell 集成，必须适当命名可执行
    \\    文件，或手动 source shell 集成脚本。
;

pub const @"initial-window" =
    \\控制运行 Ghostty 时是否创建初始窗口。注意，若 `quit-after-last-window-closed` 为
    \\`true` 且已设置 `quit-after-last-window-closed-delay`，则把 `initial-window` 设为
    \\`false` 意味着：若始终没有创建任何窗口，Ghostty 会在所配置的延迟后退出。仅在
    \\Linux 和 macOS 上实现。
;

pub const input =
    \\启动时作为输入发送给命令的数据。
    \\
    \\Ghostty 会按常规规则启动所配置的 `command`，随后在任何其他输入之前，把此处指定
    \\的数据写入 pty。
    \\
    \\这些字节会原样发送，不作额外编码。因此对可能包含控制字符的输入需保持谨慎，它们
    \\可被用来在 shell 中执行程序。
    \\
    \\该值的格式为：
    \\
    \\  * `raw:<string>` - 原样发送文本。此处使用 Zig 字符串字面量语法，因此可以指定
    \\    控制字符和其他标准转义。
    \\
    \\  * `path:<path>` - 读取一个文件路径并发送其内容。该路径必须指向长度有限的文件，
    \\    例如不要使用 `/dev/stdin` 或 `/dev/urandom` 之类的设备，它们会让终端启动
    \\    无限期阻塞。文件大小上限为 10MB，以防内存占用过高。若文件超过该大小，应自行
    \\    编写脚本读取文件并发送给终端。
    \\
    \\若未找到有效前缀，则视为 `raw:` 输入。这是出于易用性的取舍，让常见情形下可以直接
    \\写 `input = "Hello, world!"`，而无需为每个值都加 `raw:` 前缀。
    \\
    \\该配置可重复多次以发送更多数据。各段数据会直接拼接，中间不插入任何分隔字符
    \\（例如不会插入换行）。
    \\
    \\若任一输入来源不存在，则所有输入都不会被发送。输入来源要到终端启动时才会校验，
    \\因此缺失的路径不会在配置校验阶段暴露出来。
    \\
    \\在运行时更改该配置只会影响新建的终端。
    \\
    \\自 1.2.0 起可用。
;

pub const @"key-remap" =
    \\在 Ghostty 内部重映射修饰键。这样可以在应用层面交换或重新指定修饰键，而不影响
    \\系统全局设置。
    \\
    \\格式为 `from=to`，其中 `from` 和 `to` 都是修饰键名。可以使用 `ctrl`、`alt`、
    \\`shift`、`super`（macOS 上为 `cmd`/`command`）这类通用名称，也可以使用
    \\`left_ctrl`、`right_alt` 等分左右的名称。
    \\
    \\该配置 **不会** 改变 Ghostty 之外的键盘布局或按键编码。例如在 macOS 上，即使把
    \\`option` 重映射为 `ctrl`，`option+a` 仍可能产生 `å`。桌面环境通常在 Ghostty
    \\收到按键事件之前就已处理完键盘布局。
    \\
    \\示例：
    \\
    \\    key-remap = ctrl=super
    \\    key-remap = left_control=right_alt
    \\
    \\重要说明：
    \\
    \\* 这是单向重映射。若把 `ctrl=super`，则物理 Ctrl 键表现为 Super，而 Super 键
    \\  仍然是 Super。
    \\
    \\* 重映射不具有传递性。若同时设置 `ctrl=super` 和 `alt=ctrl`，按下 Alt 会产生
    \\  Ctrl，而 **不是** Super。
    \\
    \\* 该配置同时影响快捷键匹配与终端输入编码，但 **不会** 影响键盘布局，也不会影响
    \\  按键在到达 Ghostty 之前如何被解释。例如在 macOS 上，即使把 `option` 重映射为
    \\  `ctrl`，`option+a` 仍可能产生 `å`。
    \\
    \\* 通用修饰键（例如 `ctrl`）同时匹配左右两侧的物理键。若只想重映射其中一侧，请
    \\  使用分左右的名称（例如 `left_ctrl`）。
    \\
    \\还有一些边界场景的表现可能不符合直觉，但按该功能的设计属于预期行为：
    \\
    \\* 在 macOS 上，主菜单中的快捷键会在任何重映射之前触发。这是因为菜单激活由 macOS
    \\  自身处理，发生在 Ghostty 收到按键事件之前。要绕开该问题，应先解绑相应菜单项，
    \\  再用所需的修饰键重新绑定。
    \\
    \\该配置可重复多次，以指定多组重映射。
;

pub const keybind =
    \\快捷键绑定。格式为 `trigger=action`。重复的触发条件会覆盖此前设置的值。动作列表
    \\可在文档中查阅，或使用 `ghostty +list-actions` 命令获取。
    \\
    \\触发条件（Trigger）：以 `+` 分隔的按键与修饰键列表。例如：`ctrl+a`、
    \\`ctrl+shift+b`、`up`。
    \\
    \\若按键是单个 Unicode 码位，则该触发条件会匹配任何产生该码位的按键动作。这会受
    \\键盘布局影响。例如 `a` 在 QWERTY 键盘上匹配 `a` 键，而在 AZERTY 键盘上匹配 `q`
    \\键（假定物理布局为美式）。
    \\
    \\对于 Unicode 码位，匹配方式是比较修饰键集合与未加修饰的码位。未加修饰的码位在
    \\其他软件中有时称为“未按 shift 的字符”，但这里考虑的是全部修饰键，而不只是 shift。
    \\例如 `ctrl+a` 匹配 `a`，但不匹配 `ctrl+shift+a`（在美式键盘上即 `A`）。
    \\
    \\此外，码位匹配不区分大小写，未加修饰的码位在比较前总会做大小写折叠。因此配置的
    \\`ctrl+A` 会在按下 `ctrl+a` 时匹配。注意这意味着某些组合键在特定键盘布局下无法
    \\实现。例如在美式键盘上 `ctrl+_` 是不可能的，因为 `_` 是 `shift+-`，而
    \\`ctrl+shift+-` 并不等于 `ctrl+_`（因为修饰键不匹配）。关于不可能的组合键，Qt
    \\开发者撰写的这份资料讲解得很好：
    \\https://doc.qt.io/qt-6/qkeysequence.html#keyboard-layout-issues
    \\
    \\物理键码可使用 [W3C 规范](https://www.w3.org/TR/uievents-code/)中定义的任意键码
    \\指定。例如 `KeyA` 会匹配美式标准键盘上的物理 `a` 键，与键盘布局无关。这些键码
    \\区分大小写。
    \\
    \\出于美观考虑，W3C 键码也支持蛇形命名。例如 `key_a` 等价于 `KeyA`。唯一的例外是
    \\功能键，例如 `F1` 写作 `f1`（不带下划线）。这源于内部代码使用蛇形命名，但该写法
    \\是有意支持并经过测试的，可放心使用。它允许写出全小写的绑定，笔者认为这样更美观。
    \\
    \\`insert`、`up`、`f5` 等功能键同样使用前述 W3C 规范中定义的键名指定。
    \\
    \\物理键的匹配优先级始终高于 Unicode 码位，因此若同时指定了 `a` 和 `KeyA`，无论
    \\配置顺序如何，都会使用物理键。
    \\
    \\特殊键 `catch_all` 可用于匹配任何未被其他绑定占用的按键。它可与修饰键组合，例如
    \\`ctrl+catch_all` 会匹配任何与 `ctrl` 同时按下且未被其他绑定占用的按键。查找绑定
    \\时，Ghostty 先尝试匹配带修饰键的 `catch_all`；若未匹配到且事件带有修饰键，则回退
    \\到不带修饰键的 `catch_all`。
    \\
    \\有效的修饰键为 `shift`、`ctrl`（别名：`control`）、`alt`（别名：`opt`、`option`）
    \\和 `super`（别名：`cmd`、`command`）。可以使用修饰键本名或别名。调试快捷键时，
    \\输出中始终使用非别名的修饰键名。
    \\
    \\注意：键盘上的 fn 键或“地球仪”键不支持作为修饰键。这是 Ghostty 所依赖的操作系统
    \\与图形工具包的限制。
    \\
    \\关于触发条件的一些补充说明：
    \\
    \\  * 修饰键不能重复，`ctrl+ctrl+a` 无效。
    \\
    \\  * 修饰键与按键可以任意顺序排列，`shift+a+ctrl` 虽然 *怪异* 但有效。
    \\
    \\  * 只允许一个按键输入，`ctrl+a+b` 无效。
    \\
    \\也可以用 `>` 分隔多个触发条件，要求按顺序触发才执行动作。例如
    \\`ctrl+a>n=new_window` 只有在用户先按 `ctrl+a`、再单独按 `n` 时才触发
    \\`new_window` 动作。在其他软件中，这有时称为引导键（leader key）、组合键
    \\（key chord）、键位表（key table）等。序列的段数没有硬性上限。
    \\
    \\警告：若把序列写作 `ghostty` 的命令行参数，通常需要给该快捷键加引号，因为 `>`
    \\在多数 shell 中是特殊字符。示例：ghostty --keybind='ctrl+a>n=new_window'
    \\
    \\触发序列有一些特殊处理：
    \\
    \\  * Ghostty 会无限期等待序列中的下一个按键，无法指定超时。要强制输出前缀键，
    \\    唯一的办法是另外绑定一个专门输出该键的快捷键（例如
    \\    `ctrl+a>ctrl+a=text:foo`），或按下一个未绑定的键，此时两个键都会发送给程序。
    \\
    \\  * 若在序列过程中按下未绑定的键，且存在会 `ignore` 该输入的 `catch_all` 绑定，
    \\    则整个序列被丢弃，不产生任何效果。否则整个序列会被编码并发送给运行中的程序，
    \\    如同没有设置过任何快捷键。
    \\
    \\  * 若序列中的某个前缀此前已被绑定，则该序列会覆盖此前的绑定。例如 `ctrl+a` 绑定
    \\    到 `new_window`，而 `ctrl+a>n` 绑定到 `new_tab`，则按下 `ctrl+a` 不会有任何
    \\    效果。
    \\
    \\  * 承上，若此前已绑定的序列前缀被用于一个新的非序列绑定，则此前绑定的整个序列都
    \\    会被解绑。例如先绑定了 `ctrl+a>n` 和 `ctrl+a>t`，之后又直接绑定 `ctrl+a`，
    \\    则 `ctrl+a>n` 和 `ctrl+a>t` 都会失效。
    \\
    \\  * 带 `global:` 或 `all:` 前缀的触发条件不允许使用触发序列。这是我们未来可能
    \\    解除的限制。
    \\
    \\动作（Action）是触发条件满足时要执行的操作，格式为 `action` 或 `action:param`。
    \\后一种形式只在该动作需要参数时有效。
    \\
    \\  * `ignore` - 什么也不做，忽略该按键输入。可用于把某些输入变为无效。
    \\
    \\  * `unbind` - 移除该绑定。此前的动作会被移除，若按键可打印则会透传给子命令。
    \\    unbind 会移除任何匹配的触发条件，包括带 `physical:` 前缀的触发条件（无需
    \\    指定该前缀）。
    \\
    \\  * `csi:text` - 发送一个 CSI 序列。例如 `csi:A` 发送“光标上移”。
    \\
    \\  * `esc:text` - 发送一个转义序列。例如 `esc:d` 删除到右侧单词末尾。
    \\
    \\  * `text:text` - 发送一个字符串，使用 Zig 字符串字面量语法。例如 `text:\x15`
    \\    发送 Ctrl-U。
    \\
    \\  * 其余所有动作可在文档中查阅，或使用 `ghostty +list-actions` 命令获取。
    \\
    \\关于动作的一些说明：
    \\
    \\  * `:` 之后的参数按原样取用。双引号或其他机制会被包含在内且 **不会** 被解析。
    \\    若要发送包含空格的字符串值，请把整个触发条件/动作用双引号括起来。示例：
    \\    `--keybind="up=csi:A B"`
    \\
    \\keybind 还可指定一些额外的特殊值：
    \\
    \\  * `keybind=clear` 会清除所有已设置的快捷键。警告：这会移除在此之前的 **全部**
    \\    快捷键，包括默认快捷键。
    \\
    \\快捷键的触发条件可加上一些特殊前缀以改变其行为，这些前缀为：
    \\
    \\ * `all:`
    \\
    \\   使该快捷键作用于所有终端界面。默认情况下快捷键只作用于聚焦的终端界面；加上该
    \\   前缀后，快捷键会发送给所有终端界面。该前缀只对界面相关的动作有意义，对本就
    \\   全局的动作（例如 `quit`）没有影响。
    \\
    \\   自 1.0.0 起可用。
    \\
    \\ * `global:`
    \\
    \\   使该快捷键全局生效。默认情况下快捷键只在 Ghostty 内部、且满足相应条件时才生效
    \\   （应用已聚焦，有时还要求终端已聚焦等）。若希望快捷键在整个系统范围内生效
    \\   （例如 Ghostty 未聚焦时也生效），请指定该前缀。该前缀隐含 `all:`。
    \\
    \\   注意：该前缀并非在所有环境下都有效，详见下文补充说明。
    \\
    \\   在 macOS 上自 1.0.0 起可用，在 GTK 上自 1.2.0 起可用。
    \\
    \\ * `unconsumed:`
    \\
    \\   不消费该输入。默认情况下快捷键会消费输入，即对应的编码（若有）不会发送给终端中
    \\   运行的程序。若希望把编码后的值发送给程序，请在整条快捷键前加上 `unconsumed:`
    \\   前缀，例如 `unconsumed:ctrl+a=reload_config`。无论该设置如何，带 `global:`
    \\   或 `all:` 前缀的快捷键始终消费输入，因为它们不与特定终端界面关联，永远不会被
    \\   编码。
    \\
    \\   自 1.0.0 起可用。
    \\
    \\ * `performable:`
    \\
    \\   仅在动作确实可执行时才消费输入。例如 `copy_to_clipboard` 动作只在存在可复制的
    \\   选区时才消费输入；若没有选区，Ghostty 的行为如同未设置该快捷键。该前缀对带
    \\   `global:` 或 `all:` 前缀的快捷键无效。对于按键序列，若动作不可执行则会重置该
    \\   序列（表现与完全未设置快捷键一致）。
    \\
    \\   可执行判定型（performable）的快捷键不会作为菜单快捷键出现在应用菜单中，因为
    \\   菜单快捷键会强制执行动作而不考虑终端状态。此类快捷键仍然有效，只是不会在菜单中
    \\   显示为快捷键标签。
    \\
    \\   自 1.1.0 起可用。
    \\
    \\不同前缀组合下的触发条件并不互相独立。例如 `ctrl+a` 与 `global:ctrl+a` 并非两条
    \\不同的快捷键，后设置的会覆盖先设置的。在该例中最终生效的是 `global:` 快捷键。
    \\
    \\可以同时指定多个前缀。例如 `global:unconsumed:ctrl+a=reload_config` 会让该快捷键
    \\全局生效，同时不消费输入，用于重新加载配置。
    \\
    \\在 macOS 上，该功能要求已授予 Ghostty 辅助功能权限。当指定了 `global:` 快捷键
    \\且 Ghostty 启动或重新加载配置时，Ghostty 会尝试请求这些权限。若权限未被授予，该
    \\快捷键不会生效。在 macOS 上，可在“系统设置 -> 隐私与安全性 -> 辅助功能”中找到
    \\这些权限。
    \\
    \\自 Ghostty 1.4.0 起，Linux 上的全局快捷键主要通过
    \\[`vicinae-hotkey-v1`](https://github.com/vicinaehq/vicinae-wayland-protocols/tree/main/staging/vicinae-hotkey)
    \\协议实现，以下 Wayland 合成器与桌面环境开箱即可支持：
    \\
    \\  - Hyprland 0.56.0 及以上版本
    \\
    \\在 X11 上，或所用 Wayland 合成器/桌面环境不支持 `vicinae-hotkey-v1` 时，则改用
    \\应用更广泛的
    \\[XDG 全局快捷键](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.GlobalShortcuts.html)
    \\协议。
    \\
    \\注意：XDG 全局快捷键依赖一个可用的 XDG Desktop Portal 实现，**且该实现须为配合
    \\所用桌面环境或合成器而设计**。请确认已安装正确的实现。
    \\
    \\已知支持 XDG 全局快捷键协议的桌面环境包括：
    \\
    \\ - KDE Plasma [5.27](https://kde.org/announcements/plasma/5/5.27.0/#wayland)
    \\   及以上版本，且已安装 `xdg-desktop-portal-kde`
    \\
    \\ - GNOME [48](https://release.gnome.org/48/#and-thats-not-all) 及以上版本，
    \\   且已安装 `xdg-desktop-portal-gnome`
    \\
    \\ - 0.56.0 之前版本的 Hyprland，且已安装 `xdg-desktop-portal-hyprland`。
    \\   **需要手动配置。** 请参照 [Hyprland Wiki](https://wiki.hypr.land/Configuring/Basics/Binds/#dbus-global-shortcuts)
    \\   中的步骤，正确设置基于 D-Bus 的全局快捷键。
    \\
    \\两种协议都未实现的桌面环境与合成器不支持全局快捷键，例如基于 wlroots 的合成器
    \\Sway（参见[上游 issue](https://github.com/emersion/xdg-desktop-portal-wlr/issues/240)）
    \\和 COSMIC。
    \\
    \\## 链式动作
    \\
    \\一条快捷键可以对应多个动作：后续动作使用 `chain` 关键字指定。快捷键被触发时，
    \\所有链式动作会按顺序执行。语法为：
    \\
    \\```ini
    \\keybind = ctrl+a=new_window
    \\keybind = chain=goto_split:left
    \\```
    \\
    \\这会把 `ctrl+a` 绑定为先打开新窗口，再把焦点移到左侧分屏。每条 `chain` 记录都会
    \\向最近定义的那条快捷键追加一个动作。可以链接任意多个动作：
    \\
    \\```ini
    \\keybind = ctrl+a=new_window
    \\keybind = chain=goto_split:left
    \\keybind = chain=toggle_fullscreen
    \\```
    \\
    \\链式动作不能带 `global:` 或 `unconsumed:` 之类的前缀。原快捷键上的标志适用于整条
    \\动作链。
    \\
    \\链式动作同样适用于按键序列，例如：
    \\
    \\```ini
    \\keybind = ctrl+a>n=new_window
    \\keybind = chain=goto_split:left
    \\````
    \\
    \\用于按键序列时，链式动作作用于该序列中最近定义的那条绑定。
    \\
    \\链式快捷键自 Ghostty 1.3.0 起可用。
    \\
    \\## 键位表
    \\
    \\还可以创建具名的快捷键集合，称为“键位表”（key table）。键位表必须被显式激活，其中
    \\的绑定才会生效。该机制可用于实现“复制模式”“vim 模式”等功能。概括地说，它可以实现
    \\模态键盘输入。
    \\
    \\键位表使用 `<table>/<binding>` 语法定义。其中 `<binding>` 就是上文所述的全部快捷键
    \\写法，`<table>` 是键位表的名称。表名可包含除 `/`、`=`、`+` 和 `>` 之外的任意字符，
    \\其中 `+` 和 `>` 为快捷键语法保留（分别用于修饰键组合与按键序列）。例如
    \\`foo/ctrl+a=new_window` 会在名为 `foo` 的表中定义一条绑定。
    \\
    \\键位表通过绑定动作 `activate_key_table:<name>` 和 `deactivate_key_table` 激活与
    \\停用。还存在其他与键位表相关的绑定动作，完整列表见文档。这些动作是与键位表交互的
    \\主要方式。
    \\
    \\绑定查找从最内层的表向外进行，因此除非在内层表中显式解绑，默认表中的快捷键始终
    \\可用。
    \\
    \\键位表有一些特殊语法与处理方式：
    \\
    \\  * `<name>/`（不带绑定）用于定义并清空一个表，重置其全部快捷键与设置。
    \\
    \\  * 无法激活已经处于最内层的表，此类尝试会被忽略。不过只要不是最内层，同一个表可以
    \\    在栈中多次出现（例如 `A -> B -> A -> B` 有效，而 `A -> B -> B` 无效）。
    \\
    \\  * 可用 `activate_key_table_once:<name>` 以一次性模式激活某个表。一次性表在任何
    \\    非 catch-all 绑定被触发后会自动停用。
    \\
    \\  * 按键序列在表内同样有效：`foo/ctrl+a>ctrl+b=new_window`。若按下无效按键，序列
    \\    结束，但该表仍保持激活。
    \\
    \\  * 链式动作在表内同样有效，`chain` 关键字作用于该表中最近定义的那条绑定。例如
    \\    设置了 `table/ctrl+a=new_window` 后，可用 `chain=text:hello` 进行链接。
    \\    重要提示：`chain` 本身不加表名前缀，因为它作用于任意表中最近定义的那条绑定。
    \\
    \\  * `global:` 之类的前缀在表内同样有效：`foo/global:ctrl+a=new_window`。
    \\
    \\键位表自 Ghostty 1.3.0 起可用。
;

pub const language =
    \\将 Ghostty 图形界面的语言设置为系统默认语言以外的语言。例如：
    \\
    \\    language = de
    \\
    \\会强制 Ghostty 图形界面中的文本使用德语，而非系统默认语言。
    \\
    \\该设置不影响在 Ghostty _内部_ 运行的程序所使用的语言，那些程序仍会使用系统
    \\默认语言。Ghostty 中还有许多非图形界面元素未被翻译，该设置对它们同样无效。
    \\
    \\警告：该设置无法在运行时重新加载。要更改语言，必须完全重启 Ghostty。
    \\
    \\仅限 GTK。
    \\自 1.3.0 起可用。
;

pub const link =
    \\用正则表达式匹配终端文本，并把点按该文本关联到某个动作。可用于匹配 URL、文件路径
    \\等。动作可以是用系统打开程序打开（例如 `open` 或 `xdg-open`），也可以是执行任意
    \\绑定动作。
    \\
    \\配置在前的链接优先级高于配置在后的链接。
    \\
    \\始终存在一条默认链接，用于匹配 URL 并交由系统打开程序打开。该默认链接可通过
    \\`link-url` 禁用。
    \\
    \\TODO：该项目前还无法设置！
;

pub const @"link-osc8" =
    \\启用由 OSC 8 转义序列创建的超链接。禁用后，OSC 8 超链接不会被高亮、预览、复制或
    \\打开。
    \\
    \\该项不影响由 `link-url` 控制的 URL 匹配。
    \\
    \\自 1.4.0 起可用。
;

pub const @"link-previews" =
    \\为匹配到的 URL 显示链接预览。
    \\
    \\设为 true 时，所有匹配到的 URL 都会显示链接预览；设为 false 时从不显示；设为
    \\"osc8" 时仅为由 OSC 8 序列创建的超链接显示预览（此时链接文本可能与链接目标不同）。
    \\
    \\自 1.2.0 起可用。
;

pub const @"link-url" =
    \\启用 URL 匹配。按住 control（Linux）或 command（macOS）并悬停时匹配 URL，并用
    \\该链接对应的系统默认程序打开。
    \\
    \\在所有已配置的链接（参见 `link`）中，URL 匹配器的优先级始终最低。若要自定义 URL
    \\匹配，请使用 `link` 并禁用该项。
;

pub const @"linux-cgroup" =
    \\把每个界面（标签页、分屏、窗口）放入一个临时 `systemd` scope。
    \\
    \\这样可以按界面进行资源管理。例如某个 shell 程序占用内存过多时，OOM 监控只会终止
    \\该 shell，而不是整个 Ghostty 进程；同样，某个 shell 程序占用 CPU 过多时，只有该
    \\界面会被限速。
    \\
    \\这会使启动变慢（约一百毫秒），因此默认值为 "single-instance"。在单实例模式下只有
    \\一个 Ghostty 实例在运行（参见 gtk-single-instance），因此该启动开销只需承担一次。
    \\此外单实例的 Ghostty 更可能拥有大量窗口、标签页等，cgroup 隔离的收益也更大。
    \\
    \\该功能需要 `systemd`。若 `systemd` 不可用，cgroup 初始化会失败。默认情况下这不会
    \\妨碍 Ghostty 工作（参见 `linux-cgroup-hard-fail`）。
    \\
    \\更改该值并重新加载配置不会影响已有界面。
    \\
    \\有效值为：
    \\
    \\  * `never` - 从不使用 cgroups。
    \\  * `always` - 始终使用 cgroups。
    \\  * `single-instance` - 仅对以单实例应用方式启动的 Ghostty 实例启用 cgroups
    \\    （参见 gtk-single-instance）。
;

pub const @"linux-cgroup-hard-fail" =
    \\若为 false，则创建临时 `systemd` scope（用于 `linux-cgroup`）允许失败，且失败会被
    \\忽略。若把 cgroup 隔离视为“锦上添花”而非关键的资源管理特性，该取值很有用，因为
    \\即使 `systemd` API 调用失败，界面创建也不会失败。
    \\
    \\若为 true，则任何临时 `systemd` scope 创建失败都会导致界面创建失败。
    \\
    \\更改该值并重新加载配置不会影响已有界面。
;

pub const @"linux-cgroup-memory-limit" =
    \\单个终端进程（标签页、分屏、窗口等）的内存上限，以字节为单位。若未设置则不施加
    \\内存上限。
    \\
    \\注意该配置设置的是临时 `systemd` scope 上的 `MemoryHigh`，属于软限制。应另行配置
    \\`systemd-oom` 之类的机制，以终止内存压力过高的进程。
    \\
    \\更改该值并重新加载配置不会影响已有界面。
    \\
    \\更多信息参见 `systemd.resource-control` 手册页：
    \\https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html
;

pub const @"linux-cgroup-processes-limit" =
    \\单个终端进程（标签页、分屏、窗口等）的进程数上限。若未设置则不施加上限。
    \\
    \\注意该配置设置的是临时 `systemd` scope 上的 `TasksMax`，属于硬限制。
    \\
    \\更改该值并重新加载配置不会影响已有界面。
    \\
    \\更多信息参见 `systemd.resource-control` 手册页：
    \\https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html
;

pub const @"macos-applescript" =
    \\若为 true，Ghostty 在 macOS 上会暴露并处理内置的 AppleScript 字典。
    \\
    \\若为 false，所有 AppleScript 交互都会被禁用，包括 AppleScript 命令，以及对窗口、
    \\标签页和终端的 AppleScript 对象查找。
    \\
    \\默认值为 true。
;

pub const @"macos-auto-secure-input" =
    \\若为 true，macOS 上的 Ghostty 在检测到正在显示密码提示时会自动启用“安全输入”功能。
    \\
    \\“安全输入”是 macOS 的一项安全特性，可阻止应用读取键盘事件。始终可通过
    \\`Ghostty > 安全键盘输入` 菜单项手动启用。
    \\
    \\注意，自动检测密码提示基于启发式判断，未必总能符合预期。具体来说，它在 SSH 连接
    \\中不起作用，也可能存在其他失效场景。
    \\
    \\禁用该特性的一个理由是：若发现它干扰了正当的辅助功能软件（或使用辅助功能 API 的
    \\软件），因为安全输入会阻止任何应用读取键盘事件。
;

pub const @"macos-custom-icon" =
    \\自定义图标文件的绝对路径。
    \\支持的格式包括 PNG、JPEG 和 ICNS。
    \\
    \\默认为 `~/.config/ghostty/Ghostty.icns`
;

pub const @"macos-dock-drop-behavior" =
    \\控制把文件或文件夹拖放到 macOS 程序坞中 Ghostty 图标上时的开窗行为。
    \\
    \\有效值为：
    \\
    \\  * `new-tab` - 在当前窗口中新建标签页；若没有窗口则新建窗口。
    \\  * `new-window` - 无条件新建窗口。
    \\
    \\默认值为 `new-tab`。
    \\
    \\该设置仅在 macOS 上受支持，在其他平台上无效。
;

pub const @"macos-hidden" =
    \\若为 true，程序坞和应用切换器中的 macOS 图标会被隐藏。该配置主要面向以快速终端
    \\模式为主的使用者。
    \\
    \\注意，设为 true 意味着键盘布局变化将不再自动生效。
    \\
    \\该配置控制 macOS 应用是否被排除在程序坞和应用切换器之外，即处于“隐藏”状态。它主要
    \\面向以快速终端模式为主的使用者，但作为通用配置适用于任何场景。
    \\
    \\可用取值：
    \\
    \\  * `never` - macOS 应用从不隐藏。
    \\  * `always` - macOS 应用始终隐藏。
    \\
    \\注意：macOS 应用处于隐藏状态时，键盘布局变化将不再自动生效。这是 macOS 的限制。
    \\
    \\自 1.2.0 起可用。
;

pub const @"macos-icon" =
    \\自定义 macOS 应用图标。
    \\
    \\该配置只影响出现在程序坞、应用切换器等处的图标，不影响访达中的图标——后者由已签名
    \\应用包中的硬编码值控制，无法在运行时更改。关于具体影响范围，参见 Apple 关于
    \\`NSApplication.icon` 的文档，Ghostty 正是通过该 API 设置图标的。
    \\
    \\有效值：
    \\
    \\ * `official` - 使用官方 Ghostty 图标。
    \\ * `blueprint`、`chalkboard`、`microchip`、`glass`、`holographic`、`paper`、
    \\   `retro`、`xray` - 由艺术家手工创作的官方 Ghostty 图标变体（非 AI 生成）。
    \\ * `custom` - 使用完全自定义的图标，其位置须通过额外的 `macos-custom-icon` 配置
    \\   指定。
    \\ * `custom-style` - 使用官方 Ghostty 图标，但对各图层应用自定义样式。自定义样式
    \\   须通过额外的 `macos-icon` 前缀配置指定。该样式要求同时设置
    \\   `macos-icon-ghost-color` 和 `macos-icon-screen-color`。
    \\
    \\警告：`custom-style` 选项尚属 _实验性_。自定义样式的格式将来可能变化，具体可用的
    \\图层与定制选项仍在敲定中。
    \\
    \\其他注意事项：
    \\
    \\  * 更新对话框中的图标始终是官方图标。这是因为更新对话框由另一套框架管理，定制它
    \\    需要相当大的工作量。
;

pub const @"macos-icon-frame" =
    \\macOS 应用图标外框所用的材质。
    \\
    \\有效值：
    \\
    \\ * `aluminum` - 拉丝铝外框。这是默认值。
    \\ * `beige` - 经典的 90 年代电脑米色外框。
    \\ * `plastic` - 有光泽的深色塑料外框。
    \\ * `chrome` - 亮面镀铬外框。
    \\
    \\注意：当 `macos-icon` 设为 `custom-style` 时，该配置为必填项。
;

pub const @"macos-icon-ghost-color" =
    \\macOS 应用图标中幽灵的颜色。
    \\
    \\注意：当 `macos-icon` 设为 `custom-style` 时，该配置为必填项。
    \\
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
;

pub const @"macos-icon-screen-color" =
    \\macOS 应用图标中屏幕部分的颜色。
    \\
    \\屏幕采用线性渐变，因此可以指定构成该渐变的多个颜色。最多可用逗号分隔 64 个颜色，
    \\写作十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。第一个颜色位于渐变底部，
    \\最后一个颜色位于渐变顶部。
    \\
    \\注意：当 `macos-icon` 设为 `custom-style` 时，该配置为必填项。
;

pub const @"macos-non-native-fullscreen" =
    \\只要不是 false，macOS 上的全屏模式就不使用原生全屏，而是不带动画地把窗口全屏并
    \\使用一个新的 Space。由于不使用动画，它比原生全屏模式更快。
    \\
    \\重要提示：该模式下标签页 **无法使用**。非原生全屏会移除标题栏，而 macOS 原生标签页
    \\需要标题栏。若要使用标签页，请勿使用该模式。
    \\
    \\若对带标签页的窗口执行全屏，当前聚焦的标签页会进入全屏，其余标签页则留在后台的
    \\另一个窗口中。可用 command+波浪号等常规窗口切换快捷键切到该窗口。退出全屏后，窗口
    \\会恢复到此前的标签页状态。
    \\
    \\允许的取值为：
    \\
    \\  * `true` - 使用非原生 macOS 全屏并隐藏菜单栏
    \\  * `false` - 使用原生 macOS 全屏
    \\  * `visible-menu` - 使用非原生 macOS 全屏并保持菜单栏可见
    \\  * `padded-notch` - 使用非原生 macOS 全屏并隐藏菜单栏，同时确保窗口不被带刘海
    \\    设备上的刘海遮挡。刘海周围的区域目前保持透明，将来可能会用窗口背景色填充。
    \\
    \\在运行时更改该选项有效，但只在窗口下一次进入全屏时生效。若窗口已处于全屏，会保留
    \\此前的设置，直到退出全屏为止。
;

pub const @"macos-option-as-alt" =
    \\macOS 没有独立的 “alt” 键，取而代之的是行为略有不同的 “option” 键。在 macOS 上，
    \\option 键加某个字符默认有时会产生一个 Unicode 字符，例如在美式标准布局下 option-b
    \\产生 “∫”。若希望在终端程序或 shell 的快捷键中把 “option” 当作 “alt” 使用，该行为
    \\可能并不理想。
    \\
    \\该配置可改变上述行为，使 option 被视为 alt。
    \\
    \\默认行为（未设置时）取决于当前的键盘布局。若键盘布局属于下列之一，则默认值为
    \\"true"，否则默认值为 "false"。默认值为 "true" 的键盘布局有：
    \\
    \\  - 美式标准（U.S. Standard）
    \\  - 美式国际（U.S. International）
    \\
    \\注意，若某个 *Option* 序列不产生可打印字符，则无论该设置为何都会被视为 *Alt*
    \\（例如 `alt+ctrl+a`）。
    \\
    \\可显式设置的取值：
    \\
    \\若为 `true`，*Option* 键会被视为 *Alt*。这样期望 *Alt* 的终端序列可正常工作，但
    \\若原本通过 *Alt* 键输入 Unicode 序列，该功能会失效。
    \\
    \\可设为 `false` 以恢复 macOS 的 *Alt* 键 Unicode 序列，但这会使期望 *Alt* 的终端
    \\序列失效。
    \\
    \\取值 `left` 或 `right` 分别只对左侧或右侧的 *Option* 键启用该行为。
;

pub const @"macos-secure-input-indication" =
    \\若为 true，Ghostty 会在安全输入启用时显示图形提示。一般建议保留该提示，以便知晓
    \\安全输入何时处于启用状态。
    \\
    \\通常安全输入只在显示密码提示时才会激活，或由用户手动（且通常是临时地）启用。不过
    \\若一直开着安全输入，该提示可能造成干扰，此时可以将其禁用。
;

pub const @"macos-shortcuts" =
    \\是否允许 macOS “快捷指令”控制 Ghostty。
    \\
    \\Ghostty 暴露了一系列动作，使“快捷指令”可以控制 Ghostty 并与之交互，包括新建终端、
    \\向终端发送文本、运行命令、调用任意快捷键动作等。
    \\
    \\这是一项强大的功能，但若恶意快捷指令得以安装并执行，则可能构成安全风险。因此该
    \\配置允许禁用该功能。
    \\
    \\有效值为：
    \\
    \\* `ask` - 向用户询问权限。Ghostty 会记住该选择且不再询问，机制类似麦克风访问、
    \\  摄像头访问等其他 macOS 权限。
    \\
    \\* `allow` - 允许“快捷指令”控制 Ghostty，不再询问。
    \\
    \\* `deny` - 拒绝“快捷指令”控制 Ghostty。
    \\
    \\自 1.2.0 起可用。
;

pub const @"macos-titlebar-proxy-icon" =
    \\macOS 标题栏中的代理图标是否可见。代理图标即代表当前工作目录所在文件夹的那个图标，
    \\在 macOS 内置的 Terminal.app 标题栏中可以很清楚地看到。
    \\
    \\代理图标只在原生 macOS 标题栏样式下可见。
    \\
    \\有效值为：
    \\
    \\  * `visible` - 显示代理图标。
    \\  * `hidden` - 隐藏代理图标。
    \\
    \\默认值为 `visible`。
    \\
    \\该设置可在运行时更改，并作用于所有已打开的窗口，但要等到这些窗口的工作目录再次
    \\变化后才生效。因此改完该设置后，通常需要 `cd` 到其他目录、在编辑器中打开另一个
    \\文件等，才能看到效果。
;

pub const @"macos-titlebar-style" =
    \\macOS 标题栏的样式。可用取值为："native"、"transparent"、"tabs" 和 "hidden"。
    \\
    \\"native" 样式使用完全未作定制的原生 macOS 标题栏，标题栏会与窗口主题保持一致
    \\（参见 `window-theme`）。
    \\
    \\"transparent" 样式与 "native" 相同，但标题栏透明，可透出窗口背景色。这样窗口外观
    \\更浑然一体，但相比典型的 macOS 应用略显另类，也未必适配所有主题。
    \\
    \\"transparent" 样式还会实时跟随窗口背景色的动态变化，例如通过 OSC 11 修改背景色。
    \\为了观感更佳，这只在该终端是紧贴窗口顶部的窗口、标签页或分屏时才会发生，以免出现
    \\标题栏颜色变了而顶部所有终端却不匹配的割裂感。
    \\
    \\"tabs" 样式是完全自定义的标题栏，把标签栏整合进标题栏。该标题栏始终与终端背景色
    \\保持一致。该样式有一些限制：在 macOS 13 及更早版本上，保存的窗口状态无法正确恢复
    \\标签页；macOS 14 没有该问题，其他 macOS 版本未经测试。
    \\
    \\"hidden" 样式会隐藏标题栏。但与 `window-decoration = none` 不同，它不会移除窗口
    \\边框，也不会让窗口变成直角。在运行时切换到该选项或从该选项切走，可能对已有窗口
    \\产生异常影响。
    \\
    \\取 "hidden" 时，顶部标题栏区域不再可用于拖动窗口。此时可在窗口边框的可调整大小
    \\区域按住 option 并点按来拖动窗口。这是 macOS 的标准行为，并非 Ghostty 提供的功能。
    \\
    \\默认值为 "transparent"。这是一个主观取舍，但笔者认为它观感最佳，且适用于多数场景。
    \\
    \\在运行时更改该选项只作用于新建窗口。
;

pub const @"macos-window-buttons" =
    \\macOS 标题栏中的窗口按钮是否可见。窗口按钮即多数 macOS 应用左上角那组彩色按钮，
    \\也称“红绿灯”，用于关闭、最小化和缩放窗口。
    \\
    \\当 `window-decoration = none` 或 `macos-titlebar-style = hidden` 时该设置无效，
    \\因为这些模式下窗口按钮始终隐藏。
    \\
    \\有效值为：
    \\
    \\  * `visible` - 显示窗口按钮。
    \\  * `hidden` - 隐藏窗口按钮。
    \\
    \\默认值为 `visible`。
    \\
    \\在运行时更改该选项只作用于新建窗口。
    \\
    \\自 1.2.0 起可用。
;

pub const @"macos-window-shadow" =
    \\是否启用 macOS 窗口阴影。默认值为 true。在某些窗口管理器和窗口透明度设置下，设为
    \\false 可能观感更佳。
;

pub const maximize =
    \\窗口是否以最大化状态启动。该设置作用于新建窗口，不作用于标签页、分屏等。不过它会
    \\作用于所有新建窗口，而不只是第一个。
    \\
    \\自 1.1.0 起可用。
;

pub const @"middle-click-action" =
    \\用户在终端界面上点按中键时执行的动作。
    \\
    \\有效值：
    \\  * `primary-paste` - 按 `copy-on-select` 的设定，从选区剪贴板（或系统剪贴板）
    \\     粘贴。
    \\  * `ignore` - 什么也不做，忽略中键点按。
    \\
    \\默认值为 `primary-paste`。
;

pub const @"minimum-contrast" =
    \\前景色与背景色之间的最小对比度。对比度取值介于 1 与 21 之间，取值为 1 表示允许
    \\完全没有对比（例如黑底黑字）。该值即 [WCAG 2.0 规范](https://www.w3.org/TR/WCAG20/)
    \\所定义的对比度。
    \\
    \\若只想避免出现不可见文本（与背景同色），取 1.1 较为合适；若想避免出现难以辨读的
    \\文本，取 3 或更高较为合适。取值越高，文本越可能变为纯黑或纯白。
    \\
    \\该取值不适用于 Emoji 和图片。
;

pub const @"mouse-hide-while-typing" =
    \\输入时立即隐藏鼠标指针。当鼠标被使用（按键、移动等）时，指针会重新显示。特定平台
    \\的行为可能规定了其他重新显示指针的场景，例如在 macOS 上，新建窗口、标签页或分屏
    \\时指针会重新显示。
;

pub const @"mouse-reporting" =
    \\启用或禁用鼠标上报。设为 `false` 时，即使终端程序请求鼠标上报，鼠标事件也不会
    \\上报给它们。这样便可始终用鼠标进行选择和其他终端界面交互，而不会被程序捕获鼠标
    \\输入。
    \\
    \\设为 `true`（默认值）时，终端程序可以请求鼠标上报，并按其请求的模式接收鼠标事件。
    \\
    \\该项可通过 `toggle_mouse_reporting` 快捷键动作在运行时切换。
;

pub const @"mouse-scroll-multiplier" =
    \\鼠标滚轮滚动距离的倍数。
    \\
    \\可使用 `precision:` 或 `discrete:` 前缀，只为特定类型的设备设置倍数。两者可用
    \\逗号分隔以同时设置，例如 `precision:0.1,discrete:3`。若不使用前缀，该倍数适用于
    \\所有滚动设备。前缀写法自 Ghostty 1.2.1 起引入。
    \\
    \\取值会被钳制到 [0.01, 10,000]。这两端都属于极端取值，设为任一极端都很可能带来
    \\糟糕的体验。
    \\
    \\离散设备的默认值为 "3"，精密设备的默认值为 "1"。
;

pub const @"mouse-shift-capture" =
    \\决定运行中的程序能否检测到鼠标点击时按下的 shift 键。通常 shift 键用于扩展鼠标
    \\选区。
    \\
    \\默认值 `false` 表示 shift 键不随鼠标协议发送，而是用于扩展选区。运行中的程序可
    \\通过 `XTSHIFTESCAPE` 序列有条件地覆盖该取值。
    \\
    \\取值 `true` 表示 shift 键随鼠标协议发送，但运行中的程序可通过 `XTSHIFTESCAPE`
    \\覆盖该行为。
    \\
    \\取值 `never` 与 `false` 相同，但运行中的程序无法通过 `XTSHIFTESCAPE` 覆盖该行为。
    \\取值 `always` 与 `true` 相同，但运行中的程序同样无法通过 `XTSHIFTESCAPE` 覆盖。
    \\
    \\若希望即使程序另有请求也始终让 shift 扩展鼠标选区，请设为 `never`。
    \\
    \\有效值为：
    \\
    \\  * `true`
    \\  * `false`
    \\  * `always`
    \\  * `never`
;

pub const @"notify-on-command-finish" =
    \\控制何时发送命令完成通知。共有三个选项：
    \\
    \\* `never` - 从不发送通知（默认值）。
    \\* `unfocused` - 仅当命令所在界面未聚焦时发送通知。
    \\* `always` - 始终发送通知。
    \\
    \\命令完成通知要求启用 shell 集成，或由 shell 发送 OSC 133 转义序列来标记命令的
    \\开始与结束。
    \\
    \\在 GTK 上，快捷菜单中有一项可为单条命令启用命令完成通知，其优先级高于 `never`
    \\和 `unfocused` 选项。
    \\
    \\自 1.3.0 起可用。
;

pub const @"notify-on-command-finish-action" =
    \\若已启用命令完成通知，该配置控制以何种方式通知用户。
    \\
    \\可用选项：
    \\
    \\* `bell` - 默认启用
    \\* `notify` - 默认禁用
    \\
    \\多个选项可用逗号分隔的列表组合。在选项前加 `no-` 前缀表示取反，例如
    \\`no-bell,notify`。
    \\
    \\自 1.3.0 起可用。
;

pub const @"notify-on-command-finish-after" =
    \\若已启用命令完成通知，该配置控制命令需运行多久才会发送通知。默认值为五秒。
    \\
    \\时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
    \\相加得到总时长。
    \\
    \\允许的时间单位如下：
    \\
    \\  * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
    \\  * `d` - 一个 SI 日，即 86400 秒。
    \\  * `h` - 一小时，即 3600 秒。
    \\  * `m` - 一分钟，即 60 秒。
    \\  * `s` - 一秒。
    \\  * `ms` - 一毫秒，即 0.001 秒。
    \\  * `us` 或 `µs` - 一微秒，即 0.000001 秒。
    \\  * `ns` - 一纳秒，即 0.000000001 秒。
    \\
    \\示例：
    \\  * `1h30m`
    \\  * `45s`
    \\
    \\单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
    \\避免，后续更新可能不再允许。
    \\
    \\最大值为 `584y 49w 23h 34m 33s 709ms 551µs 615ns`，超过该值会被钳制到最大值。
    \\
    \\自 1.3.0 起可用
;

pub const @"osc-color-report-format" =
    \\设置请求颜色信息的 OSC 序列的上报格式。Ghostty 目前支持 OSC 10（前景色）、
    \\OSC 11（背景色）和 OSC 4（256 色调色板）查询，默认上报的是放大后的 RGB 值，
    \\每个分量占 16 位。多数终端都采用这种上报方式。不过某些旧程序可能需要 8 位、未放大
    \\的分量。Ghostty 也支持完全关闭上报。各分量为小写十六进制值。
    \\
    \\允许的取值为：
    \\
    \\  * `none` - OSC 4/10/11 查询不返回任何回复
    \\
    \\  * `8-bit` - 颜色分量以未放大形式返回，例如 `rr/gg/bb`
    \\
    \\  * `16-bit` - 颜色分量以放大形式返回，例如 `rrrr/gggg/bbbb`
    \\
    \\默认值为 `16-bit`。
;

pub const palette =
    \\许多终端程序所使用的 256 色调色板。该配置的语法为 `N=COLOR`，其中 `N` 取 0 到
    \\255（对应终端颜色表中的 256 种颜色），`COLOR` 为常见的 RGB 颜色码（例如
    \\`#AABBCC` 或 `AABBCC`）或 X11 具名颜色。例如 `palette = 5=#BB78D9` 会设置
    \\“紫色”。
    \\
    \\调色板索引可用十进制、二进制、八进制或十六进制表示。默认按十进制解析，除非使用
    \\前缀：`0b` 表示二进制，`0o` 表示八进制，`0x` 表示十六进制。
    \\
    \\关于各颜色索引的定义及其惯常对应关系，
    \\[参见这份速查表](https://www.ditig.com/256-colors-cheat-sheet)。
    \\
    \\对多数主题而言，只需设置前 16 种颜色（0–15），调色板的其余部分（16–255）默认会
    \\自动生成（详见 `palette-generate`）。
;

pub const @"palette-generate" =
    \\是否根据基础的 16 种 ANSI 颜色自动生成扩展的 256 色调色板（索引 16–255）。
    \\
    \\这样主题作者只需指定基础的 16 种颜色，其余部分便会以一致且美观的方式自动生成。
    \\
    \\启用后，6×6×6 色立方与 24 级灰度渐变会由基础调色板插值得到，整体观感更协调。
    \\已通过 `palette` 显式设置的颜色永远不会被覆盖。
    \\
    \\默认值为 false（禁用），因为许多使用 256 色调色板的旧程序会硬编码地假定这些颜色
    \\的具体取值（多数假定为 xterm 的 256 色调色板）。不过对于希望自定义调色板又不想
    \\逐一指定全部 256 种颜色的主题作者和用户来说，该功能仍然非常有用。
    \\
    \\关于生成方式的更多信息，参见：
    \\https://gist.github.com/jake-stewart/0a8ea46159a7da2c808e5be2177e1783
    \\
    \\自 1.3.0 起可用。
;

pub const @"palette-harmonious" =
    \\在启用 `palette-generate` 时反转所生成的调色板颜色，使颜色按相反顺序排列。这样
    \\基于调色板的程序在浅色和深色模式下都能有良好表现，因为调色板始终是相对合适的
    \\颜色。
    \\
    \\默认关闭，因为部分旧式终端程序硬编码地假定调色板索引 16–231 是由暗到亮排列的，
    \\启用该项会使它们变得难以辨读。这并非一个普遍成立的假设，我们鼓励现代终端程序以
    \\更具语义的方式使用这些索引。
    \\
    \\若 `palette-generate` 已禁用，则该配置无效。
    \\
    \\更多信息参见 `palette-generate`。
    \\
    \\自 1.3.0 起可用。
;

pub const @"progress-style" =
    \\若为 `true`（默认值），终端中运行的程序可通过 ConEmu 的 OSC 9;4 转义序列显示图形化
    \\进度条。若为 `false`，进度条序列会被静默忽略。
;

pub const @"quick-terminal-animation-duration" =
    \\快速终端进入与退出动画的时长（以秒为单位）。设为 0 可完全禁用动画。该项可在运行时
    \\更改。
    \\
    \\仅在 macOS 上实现。
;

pub const @"quick-terminal-autohide" =
    \\当焦点转移到其他窗口时自动隐藏快速终端。设为 false 可让快速终端在失去焦点后仍保持
    \\打开。
    \\
    \\在 macOS 上默认为 true，在 Linux/BSD 上默认为 false。这是因为 Linux 上的全局快捷键
    \\需要系统层面的配置，可及性远不如 macOS，因此更倾向于让快速终端保持打开直到用户完成
    \\任务。该默认值未来可能变化。
;

pub const @"quick-terminal-keyboard-interactivity" =
    \\决定快速终端在何种情形下接收键盘输入。各选项行为的详细说明参见对应的
    \\[Wayland 文档](https://wayland.app/protocols/wlr-layer-shell-unstable-v1#zwlr_layer_surface_v1:enum:keyboard_interactivity)。
    \\
    \\> [!NOTE]
    \\> 各选项的具体行为在不同合成器上可能差异显著——请在自己的系统上实测，找到合适的
    \\> 取值。
    \\
    \\有效值为：
    \\
    \\ * `none`
    \\
    \\   快速终端不接收任何键盘输入。
    \\
    \\ * `on-demand`（默认值）
    \\
    \\   仅在快速终端聚焦时接收键盘输入。
    \\
    \\ * `exclusive`
    \\
    \\   快速终端始终接收键盘输入，即使当前聚焦的是其他窗口。
    \\
    \\仅在 Linux Wayland 上有效。在 macOS 上其行为始终等同于 `on-demand`。
    \\
    \\自 1.2.0 起可用。
;

pub const @"quick-terminal-position" =
    \\“快速”终端窗口的位置。要了解快速终端的更多信息，参见 `toggle_quick_terminal`
    \\绑定动作的说明。
    \\
    \\有效值为：
    \\
    \\  * `top` - 终端出现在屏幕顶部。
    \\  * `bottom` - 终端出现在屏幕底部。
    \\  * `left` - 终端出现在屏幕左侧。
    \\  * `right` - 终端出现在屏幕右侧。
    \\  * `center` - 终端出现在屏幕中央。
    \\
    \\在 macOS 上，更改该配置需要完全重启 Ghostty。
    \\
    \\注意：切换快速终端没有默认快捷键。要启用该功能，请把 `toggle_quick_terminal`
    \\动作绑定到某个按键。
;

pub const @"quick-terminal-screen" =
    \\快速终端应出现在哪个屏幕上。
    \\
    \\有效值为：
    \\
    \\ * `main` - 操作系统推荐作为主屏幕的那个屏幕。在 macOS 上即当前接收键盘输入的
    \\   屏幕。该屏幕由操作系统定义，而非由 Ghostty 选择。
    \\
    \\ * `mouse` - 鼠标当前悬停所在的屏幕。
    \\
    \\ * `macos-menu-bar` - 在 macOS 显示设置中包含菜单栏的那个屏幕。这一点略易混淆，
    \\   因为 macOS 上每个屏幕都有菜单栏，但此处指的是包含主菜单栏的那个屏幕。
    \\
    \\默认值为 `main`，因为这是操作系统推荐的屏幕。
    \\
    \\在 macOS 上，`macos-menu-bar` 使用包含菜单栏的屏幕。在 Linux/Wayland 上，
    \\`macos-menu-bar` 等同于 `main`。
    \\
    \\注意：在 Linux 上并不存在通用的“主”显示器概念。Ghostty 会优先使用合成器上报的
    \\主输出，若无法解析出主输出，则回退到 GDK 上报的第一个显示器。
;

pub const @"quick-terminal-size" =
    \\快速终端的尺寸。
    \\
    \\尺寸既可以写成屏幕尺寸（高度/宽度）的百分比，也可以写成以像素为单位的绝对值。
    \\百分比值以 `%` 结尾（例如 `20%`），像素值以 `px` 结尾（例如 `300px`）。不带后缀
    \\的裸数值属于配置错误。
    \\
    \\只指定一个尺寸时，该参数作用于快速终端的 *主轴*，主轴由其位置决定：置于顶部或底部
    \\时主轴为高度，置于左侧或右侧时为宽度。居中放置的快速终端，其主轴取决于显示器方向：
    \\横向显示器上为高度，纵向显示器上为宽度。
    \\
    \\对于非居中放置的快速终端，除非用逗号（`,`）分隔再指定第二个尺寸参数，否则 *次轴*
    \\会取最大值。百分比与像素尺寸可以混用：例如置于顶部的快速终端设为 `50%,500px`，
    \\则高度为屏幕的一半，宽度为 500 像素。
    \\
    \\自 1.2.0 起可用。
;

pub const @"quick-terminal-space-behavior" =
    \\该配置决定在 macOS 各个 Space 之间切换时快速终端的行为。macOS 的 Space 是虚拟桌面，
    \\可手动创建，也会在应用进入全屏模式时自动创建。
    \\
    \\有效值为：
    \\
    \\ * `move` - 切换到其他 Space 时，快速终端也一并移动到当前 Space。
    \\
    \\ * `remain` - 快速终端只停留在最初打开它的那个 Space 中，切换到其他 Space 时不会
    \\   跟随。
    \\
    \\默认值为 `move`。
    \\
    \\仅在 macOS 上实现。在 Linux 上其行为始终等同于 `move`。
    \\
    \\自 1.1.0 起可用。
;

pub const @"quit-after-last-window-closed" =
    \\最后一个界面关闭后是否退出应用。
    \\
    \\在 macOS 上默认值为 `false`，因为这是 macOS 应用的标准行为。在 Linux 上默认值为
    \\`true`，因为这通常更符合预期。
    \\
    \\在 Linux 上，若该项为 `true`，Ghostty 可以在最后一个窗口关闭后延迟一段可配置的
    \\时间再完全退出。参见 `quit-after-last-window-closed-delay` 的说明。
;

pub const @"quit-after-last-window-closed-delay" =
    \\控制最后一个打开的界面关闭后 Ghostty 还会继续运行多久。仅当
    \\`quit-after-last-window-closed` 也设为 `true` 时才有效。
    \\
    \\该配置的最小值为 `1s`，低于该值会被钳制到 `1s`。
    \\
    \\时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
    \\相加得到总时长。
    \\
    \\允许的时间单位如下：
    \\
    \\  * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
    \\  * `d` - 一个 SI 日，即 86400 秒。
    \\  * `h` - 一小时，即 3600 秒。
    \\  * `m` - 一分钟，即 60 秒。
    \\  * `s` - 一秒。
    \\  * `ms` - 一毫秒，即 0.001 秒。
    \\  * `us` 或 `µs` - 一微秒，即 0.000001 秒。
    \\  * `ns` - 一纳秒，即 0.000000001 秒。
    \\
    \\示例：
    \\  * `1h30m`
    \\  * `45s`
    \\
    \\单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
    \\避免，后续更新可能不再允许。
    \\
    \\最大值为 `584y 49w 23h 34m 33s 709ms 551µs 615ns`，超过该值会被钳制到最大值。
    \\
    \\默认情况下 `quit-after-last-window-closed-delay` 未设置，若
    \\`quit-after-last-window-closed` 为 `true`，Ghostty 会在最后一个窗口关闭后立即
    \\退出。
    \\
    \\仅在 Linux 上实现。
;

pub const @"resize-overlay" =
    \\控制何时显示尺寸提示浮层。尺寸提示浮层是一个短暂出现的弹出框，在调整界面大小时
    \\显示终端的尺寸。可选值为：
    \\
    \\  * `always` - 始终显示尺寸提示浮层。
    \\  * `never` - 从不显示尺寸提示浮层。
    \\  * `after-first` - 界面首次创建时不显示浮层，但此后若调整界面大小则会显示。
    \\
    \\默认值为 `after-first`。
;

pub const @"resize-overlay-duration" =
    \\若已启用尺寸提示浮层，该配置控制浮层在屏幕上显示多久后隐藏。默认值为四分之三秒，
    \\即 750 毫秒。
    \\
    \\时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
    \\相加得到总时长。
    \\
    \\允许的时间单位如下：
    \\
    \\  * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
    \\  * `d` - 一个 SI 日，即 86400 秒。
    \\  * `h` - 一小时，即 3600 秒。
    \\  * `m` - 一分钟，即 60 秒。
    \\  * `s` - 一秒。
    \\  * `ms` - 一毫秒，即 0.001 秒。
    \\  * `us` 或 `µs` - 一微秒，即 0.000001 秒。
    \\  * `ns` - 一纳秒，即 0.000000001 秒。
    \\
    \\示例：
    \\  * `1h30m`
    \\  * `45s`
    \\
    \\单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
    \\避免，后续更新可能不再允许。
    \\
    \\最大值为 `584y 49w 23h 34m 33s 709ms 551µs 615ns`，超过该值会被钳制到最大值。
    \\
    \\自 1.0.0 起可用
;

pub const @"resize-overlay-position" =
    \\若已启用尺寸提示浮层，该配置控制浮层的位置。可选值为：
    \\
    \\  * `center`
    \\  * `top-left`
    \\  * `top-center`
    \\  * `top-right`
    \\  * `bottom-left`
    \\  * `bottom-center`
    \\  * `bottom-right`
    \\
    \\默认值为 `center`。
;

pub const @"right-click-action" =
    \\用户在终端界面上点按右键时执行的动作。
    \\
    \\有效值：
    \\  * `context-menu` - 显示快捷菜单。
    \\  * `paste` - 粘贴剪贴板内容。
    \\  * `copy` - 把选中文本复制到剪贴板。
    \\  * `copy-or-paste` - 若存在选区，则把选中文本复制到剪贴板；否则粘贴剪贴板内容。
    \\  * `ignore` - 什么也不做，忽略右键点按。
    \\
    \\默认值为 `context-menu`。
;

pub const @"scroll-to-bottom" =
    \\何时将界面滚动到底部。格式为以逗号分隔的待启用选项列表。在选项前加 `no-` 前缀
    \\表示禁用该选项，省略的选项采用其默认值。
    \\
    \\可用选项：
    \\
    \\- `keystroke` 启用后，当用户按下会向 PTY 发送数据的按键时（基本上是除修饰键和
    \\  由 Ghostty 处理的快捷键之外的所有按键），将界面滚动到底部。
    \\
    \\- `output` 启用后，当有新数据需要显示时（例如终端打印了新行），将界面滚动到底部。
    \\
    \\默认值为 `keystroke, no-output`。
;

pub const @"scrollback-compression" =
    \\终端空闲时是否压缩回滚页面。
    \\
    \\Ghostty 会尽力做到仅在空闲时压缩、按需解压，因此压缩不会降低 IO 吞吐量。建议保持
    \\开启。
    \\
    \\无论该设置为何，回滚上限始终是未压缩的逻辑上限，因此禁用压缩会增加物理内存占用，
    \\但不改变保留的历史内容数量。
    \\
    \\以文本为主的终端历史通常可压缩到未压缩页面内存的约 10% 到 30%，即被压缩页面的
    \\物理内存减少 70% 到 90%。压缩带来的节省取决于具体内容。
    \\
    \\注意 Ghostty 的做法是：压缩后释放物理/常驻内存，但保留虚拟映射。因此虚拟内存
    \\占用不会下降，物理内存占用会下降。
    \\
    \\在运行时更改该项只影响后续的压缩工作。已被压缩的页面会保持压缩状态，直到其内容
    \\被访问。
;

pub const @"scrollback-limit-bytes" =
    \\回滚缓冲区的大小，以字节为单位，其中也包含活动屏幕。无论该项设为何值，可见屏幕
    \\所需的内存总会被分配，余下部分才是回滚缓冲区的上限。
    \\
    \\达到该上限后，最旧的行会从回滚缓冲区中移除。
    \\
    \\回滚内容存放在内存中，并在该上限内按需惰性分配，因此设置很大的上限并不会立即占用
    \\相应大小的内存。在启用了回滚压缩的受支持系统上，Ghostty 会在终端空闲时尝试压缩
    \\当前不可见的纯历史页面。视回滚内容而定，这可以降低物理内存占用。
    \\
    \\该上限衡量的始终是终端页面未压缩的逻辑大小。压缩并不能让 Ghostty 保留超过所配置
    \\上限的历史内容。访问已压缩的历史内容时会透明地还原，可能使终端的物理内存占用重新
    \\上升。
    \\
    \\该大小按终端界面计算，而非整个应用。
    \\
    \\另有 `scrollback-limit-lines` 可设置行数上限；若两个上限都已设置，则以先达到的
    \\那个决定何时移除回滚内容。
    \\
    \\默认值为 50 MB。设为 `unlimited` 可取消字节上限。
    \\
    \\该项可在运行时更改，但只影响新建的终端界面。
;

pub const @"scrollback-limit-lines" =
    \\回滚内容保留的最大行数，不含活动屏幕。软换行的行按多行计算。
    \\
    \\该上限是一个估计值。在内部实现上，Ghostty 只会按最小分配单元（称为“页”）为单位
    \\裁剪行。一页的大小取决于屏幕上占用了多少样式、字素等，实际可能从几行到数百行不等。
    \\重要的是无论如何内存都有上限。这意味着实际限制的行数在实践中很可能略高于配置值。
    \\
    \\默认值为 `unlimited`。另有 `scrollback-limit-bytes` 可设置字节上限；若两个上限
    \\都已设置，则以先达到的那个决定何时移除回滚内容。
    \\
    \\该项可在运行时更改，但只影响新建的终端界面。
;

pub const scrollbar =
    \\控制何时显示用于滚动回滚缓冲区的滚动条。
    \\
    \\默认值为 `system`。
    \\
    \\有效值：
    \\
    \\  * `system` - 遵循系统设置决定何时显示滚动条。在 macOS 上，仅在正在滚动或指针
    \\    悬停于滚动槽时显示滚动条。若系统设置为“始终”，则指针位于滚动槽区域时会显示
    \\    滚动条。
    \\
    \\  * `never` - 从不显示滚动条。仍可通过鼠标、快捷键动作等方式滚动，只是不会出现
    \\    表示滚动条的可视控件。
;

pub const @"search-foreground" =
    \\搜索匹配项的前景色与背景色。该配置仅适用于未聚焦的匹配项，也称候选匹配项。
    \\
    \\有效值：
    \\
    \\  - 十六进制（`#RRGGBB` 或 `RRGGBB`）
    \\  - X11 具名颜色
    \\  - "cell-foreground" 表示与单元格前景色一致
    \\  - "cell-background" 表示与单元格背景色一致
    \\
    \\默认值为金黄色背景上的黑色文本。
;

pub const @"search-selected-foreground" =
    \\当前选中的搜索匹配项的前景色与背景色。该匹配项即使用上一个/下一个搜索导航时会
    \\跳转到的聚焦匹配项。
    \\
    \\有效值：
    \\
    \\  - 十六进制（`#RRGGBB` 或 `RRGGBB`）
    \\  - X11 具名颜色
    \\  - "cell-foreground" 表示与单元格前景色一致
    \\  - "cell-background" 表示与单元格背景色一致
    \\
    \\默认值为浅桃色背景上的黑色文本。
;

pub const @"selection-clear-on-copy" =
    \\复制后是否清除选中文本。默认值为 `false`。
    \\
    \\设为 `true` 时，任何由 `copy_to_clipboard` 快捷键触发的复制操作完成后都会自动
    \\清除选中区域。需要注意的是，若复制是由 `copy-on-select` 触发的，则不会清除。
    \\
    \\设为 `false` 时，复制后选中区域仍然可见，便于确认复制了什么内容，也便于对同一
    \\选区继续执行其他操作。
;

pub const @"selection-clear-on-typing" =
    \\输入时是否清除选中文本。默认值为 `true`。这是多数终端模拟器以及文本输入框的
    \\惯常行为。若设为 `false`，输入时不会清除选中文本。
    \\
    \\“输入”在此特指任何产生数据并发送给终端内运行程序（例如 shell）的非修饰键
    \\（shift、control、alt 等）按键。此外，当进入任何预编辑或组字状态时（例如输入
    \\日语等语言），选中区域也会被清除。
    \\
    \\若设为 `false`，仍可通过单击一次或按 `escape` 手动清除选中区域。
    \\
    \\自 1.2.0 起可用。
;

pub const @"selection-foreground" =
    \\选中文本的前景色与背景色。若未设置，选中区域的颜色即为窗口背景色与前景色的反色
    \\（注意：不要与单元格的前景色/背景色混淆）。
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
    \\自 1.2.0 版本起，还可设为 `cell-foreground` 以匹配单元格前景色，或设为
    \\`cell-background` 以匹配单元格背景色。
;

pub const @"selection-word-chars" =
    \\在双击等文本选择操作中作为单词边界的字符。选择单词时，选区会在遇到其中任一字符
    \\处停止。
    \\
    \\这与 zsh 的 `WORDCHARS` 环境变量类似，区别在于此处指定的是边界字符而非单词字符。
    \\默认值包含代码与散文中通常用于分隔单词的常见分隔符和标点。
    \\
    \\该字符串中的每个字符都会成为一个单词边界。支持多字节 UTF-8 字符，但只能指定单个
    \\码位，不支持多码位序列（例如 emoji）。
    \\
    \\空字符（U+0000）始终被视为边界，无需包含在该配置中。
    \\
    \\默认值：``\t '"│`|:;,()[]{}<>$``
    \\
    \\要增删特定字符，可将该项设为自定义值。例如若希望把分号视为单词的一部分：
    \\
    \\    selection-word-chars = "\t '\"│`|:,()[]{}<>$"
    \\
    \\自 1.3.0 起可用。
;

pub const @"shell-integration" =
    \\是否启用 shell 集成的自动注入。shell 集成通过下列特性大幅提升终端使用体验：
    \\
    \\  * 上报工作目录，使新建标签页、分屏能继承前一个终端的工作目录。
    \\
    \\  * 标记提示符，使 "jump_to_prompt" 快捷键可用。
    \\
    \\  * 停留在提示符处时，关闭终端不会再要求确认。
    \\
    \\  * 使用复杂提示符时调整窗口大小，重绘效果通常好得多。
    \\
    \\允许的取值为：
    \\
    \\  * `none` - 不做任何自动注入。仍可手动配置 shell 来启用集成。
    \\
    \\  * `detect` - 根据文件名检测所用 shell。
    \\
    \\  * `bash`、`elvish`、`fish`、`nushell`、`zsh` - 使用指定 shell 的注入方案。
    \\
    \\默认值为 `detect`。
;

pub const @"shell-integration-features" =
    \\要启用的 shell 集成特性。这些特性要求已加载 Ghostty 的 shell 集成，可通过
    \\shell-integration 自动加载，也可手动加载。
    \\
    \\格式为以逗号分隔的待启用特性列表。在特性前加 `no-` 前缀表示禁用该特性。省略的特性
    \\采用其默认值，因此不需要的特性必须显式禁用。也可以用 `true` 或 `false` 一次性
    \\开启或关闭全部特性。
    \\
    \\示例：`cursor`、`no-cursor`、`sudo`、`no-sudo`、`title`、`no-title`
    \\
    \\可用特性：
    \\
    \\  * `cursor` - 在提示符处把光标设为竖线。
    \\
    \\  * `sudo` - 设置 sudo 包装器以保留 terminfo。
    \\
    \\  * `title` - 通过 shell 集成设置窗口标题。
    \\
    \\  * `ssh-env` - 启用 SSH 环境变量兼容。连接远程主机时自动把 TERM 从
    \\    `xterm-ghostty` 转换为 `xterm-256color`，并传递 COLORTERM、TERM_PROGRAM 和
    \\    TERM_PROGRAM_VERSION。远程主机是否接受这些变量，取决于其 sshd_config 是否
    \\    允许这些变量。
    \\    （自 1.2.0 起可用）
    \\
    \\  * `ssh-terminfo` - 启用在远程主机上自动安装 terminfo。连接到缺少 Ghostty
    \\    terminfo 条目的主机时，尝试用 `infocmp` 和 `tic` 安装该条目。要求本地有
    \\    `infocmp`、远程主机上有 `tic`。terminfo 在某台远程主机上安装完成后会被自动
    \\    “缓存”，以免重复安装。如有需要，可用 `+ssh-cache` 命令行动作并配合各种参数
    \\    手动管理安装缓存。
    \\    （自 1.2.0 起可用）
    \\
    \\  * `path` - 把 Ghostty 的可执行文件目录加入 PATH。即使 shell 初始化脚本重置了
    \\    PATH，这也能确保 `ghostty` 命令在 shell 中可用。在 PATH 常被系统脚本覆盖的
    \\    macOS 上尤其有用。仅在该目录尚未存在于 PATH 中时才会加入。
    \\
    \\各 SSH 特性彼此独立，也可组合使用以获得最佳体验：同时启用 `ssh-env` 与
    \\`ssh-terminfo` 时，Ghostty 会在远程主机上安装自己的 terminfo 并使用
    \\`xterm-ghostty` 作为 TERM；若 terminfo 安装失败，则回退为 `xterm-256color`
    \\并配合相应环境变量。
;

pub const @"split-divider-color" =
    \\分屏分隔线的颜色。若未设置，会选用默认值。
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
    \\
    \\自 1.1.0 起可用。
;

pub const @"split-inherit-working-directory" =
    \\若为 true，新建分屏会继承此前聚焦分屏的工作目录。若此前没有聚焦过任何分屏，则使用
    \\默认工作目录（即 `working-directory` 选项）。
;

pub const @"split-preserve-zoom" =
    \\控制 Ghostty 何时保留已放大的分屏。通常情况下，任何改变窗口内分屏树焦点或布局的
    \\操作都会取消分屏放大。该配置用于调整这一行为。
    \\
    \\设为 `navigation` 可在切换到其他分屏时（例如通过 `goto_split`）保留分屏放大状态，
    \\此时放大的分屏会变为新聚焦的分屏，而不是取消放大。
    \\
    \\任何选项都可加 `no-` 前缀以禁用该选项。
    \\
    \\示例：`split-preserve-zoom = navigation`
    \\
    \\自 1.3.0 起可用。
;

pub const @"tab-inherit-working-directory" =
    \\若为 true，新建标签页会继承此前聚焦标签页的工作目录。若此前没有聚焦过任何标签页，
    \\则使用默认工作目录（即 `working-directory` 选项）。
;

pub const term =
    \\该值将用于设置 `TERM` 环境变量。
    \\取巧之处：之所以带 `xterm` 前缀，是因为 vim 据此启用按键协议（具体来说会启用
    \\`modifyOtherKeys`）及其他特性。vim 中存在一个用于修改该行为的选项：
    \\`:set keyprotocol=ghostty:kitty`，但其实现中的一个缺陷导致该选项无法正常工作。
    \\https://github.com/vim/vim/pull/13211 修复了该问题。
;

pub const theme =
    \\要使用的主题。可以是内置主题名、自定义主题名，或自定义主题文件的绝对路径。
    \\Ghostty 还支持为浅色和深色模式分别指定不同主题，各选项在下文说明。
    \\
    \\若主题是绝对路径，Ghostty 会尝试将该文件作为主题加载。若该文件不存在或无法
    \\访问，会记录一条错误，且不再搜索其他目录。
    \\
    \\若主题不是绝对路径，Ghostty 会在两个目录中搜索与主题同名的文件。在区分大小写的
    \\文件系统上，该搜索区分大小写。除绝对路径外，主题名中包含路径分隔符属于错误。
    \\
    \\第一个目录是 Ghostty 配置目录下的 `themes` 子目录，即 `$XDG_CONFIG_HOME/ghostty/themes`
    \\或 `~/.config/ghostty/themes`。
    \\
    \\第二个目录是 Ghostty 资源目录下的 `themes` 子目录。Ghostty 自带的大量主题会被
    \\安装到该目录：在 macOS 上位于 `Ghostty.app/Contents/Resources/ghostty/themes`
    \\目录，在 Linux 上位于 `share/ghostty/themes` 目录（取决于 Ghostty “share”
    \\目录的安装位置）。
    \\
    \\要查看可用主题列表，请运行 `ghostty +list-themes`。
    \\
    \\主题文件本身就是另一个 Ghostty 配置文件，语法与配置选项完全相同。主题可以设置
    \\任何有效的配置选项，因此请勿使用来源不可信的主题文件。内置主题均经过审核，只会
    \\设置安全的配置选项。
    \\
    \\有些选项不能在主题文件中设置，原因不言自明：主题文件不能设置 `theme` 或
    \\`config-file`。在撰写本文时，若在主题文件中设置了这些选项，Ghostty 不会给出
    \\任何警告或错误，而是静默忽略。
    \\
    \\通过 background、foreground、palette 等额外指定的颜色会覆盖主题中设定的颜色。
    \\
    \\要为浅色和深色模式指定不同主题，请使用如下语法：`light:theme-name,dark:theme-name`。
    \\例如：`light:Rose Pine Dawn,dark:Rose Pine`。所有取值两侧的空白会被去除，浅色与
    \\深色的先后顺序无关紧要。采用该形式时，浅色与深色都必须指定。此时实际使用的主题
    \\取决于当前桌面环境的主题。
    \\
    \\浅色/深色主题切换目前有一些已知缺陷，将在后续更新中修复：
    \\
    \\  - macOS：切换主题时标题栏标签页样式不会更新。
;

pub const title =
    \\Ghostty 用于窗口的标题。设置后，窗口标题会始终固定为该标题，Ghostty 会忽略程序
    \\（例如 Neovim）可能发送的任何设置标题的转义序列。
    \\
    \\若想要空白标题，可用引号把值设为一个或多个空格，例如 `title = " "`，这实际上会
    \\隐藏标题。之所以必须这样做，是因为设置空值会把标题重置为运行中程序的默认值。
    \\
    \\该配置可在运行时重新加载。若已设置，所有窗口的标题都会更新；若取消设置，下一次
    \\标题变更转义序列会被采纳，但此前的变更不会追溯生效。后一种情况下，可能需要重启
    \\Neovim 之类的程序才能得到新标题。
;

pub const @"title-report" =
    \\启用或禁用标题上报（CSI 21 t）。该转义序列允许运行中的程序查询终端标题。这是一个
    \\常见的安全问题，因此默认禁用。
    \\
    \\警告：该功能轻则泄露敏感信息，重则可导致任意代码执行（配合精心构造的恶意标题以及
    \\少量用户交互）。
    \\
    \\自 1.0.1 起可用。
;

pub const @"undo-timeout" =
    \\撤销操作保持可用的时长。超过该时长后，该操作会从撤销栈中移除，无法再撤销。
    \\
    \\默认值为 5 秒。
    \\
    \\该超时按操作分别计算，即执行多个操作时，每个操作各有自己的超时。新操作不会重置
    \\此前操作的超时。
    \\
    \\把超时设为零实际上会禁用撤销操作。无法设置无限超时，但可以设置一个很大的超时值
    \\（年这一量级）来实际上取消超时。强烈不建议这样做，因为这会使撤销栈无限增长、内存
    \\占用无上限地增加，并导致终端会话永远无法真正退出。
    \\
    \\时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
    \\相加得到总时长。
    \\
    \\允许的时间单位如下：
    \\
    \\  * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
    \\  * `d` - 一个 SI 日，即 86400 秒。
    \\  * `h` - 一小时，即 3600 秒。
    \\  * `m` - 一分钟，即 60 秒。
    \\  * `s` - 一秒。
    \\  * `ms` - 一毫秒，即 0.001 秒。
    \\  * `us` 或 `µs` - 一微秒，即 0.000001 秒。
    \\  * `ns` - 一纳秒，即 0.000000001 秒。
    \\
    \\示例：
    \\  * `1h30m`
    \\  * `45s`
    \\
    \\单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
    \\避免，后续更新可能不再允许。
    \\
    \\该配置仅在 macOS 上受支持。Linux 完全不支持撤销操作，因此该配置无效。
    \\
    \\自 1.2.0 起可用。
;

pub const @"unfocused-split-fill" =
    \\用于使未聚焦分屏变暗的颜色。变暗是通过在分屏之上渲染一个半透明矩形实现的。该配置
    \\设定该矩形的颜色，可用于精细控制变暗效果。
    \\
    \\默认取背景色。
    \\
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
;

pub const @"unfocused-split-opacity" =
    \\未聚焦分屏的不透明度（透明度的反面）。未聚焦的分屏默认会略微变淡，以便看清哪个
    \\分屏处于聚焦状态。要禁用该特性，请将该值设为 1。
    \\
    \\取值为 1 表示完全不透明，取值为 0 表示完全透明。由于 “0” 并无实用价值（会让窗口
    \\看起来非常怪异），最小值为 0.15。该取值看起来仍然怪异，但至少还能看清内容。超出
    \\0.15 到 1 范围的取值会被钳制到最接近的有效值。
;

pub const @"vt-kam-allowed" =
    \\若为 true，允许在终端中使用 “KAM” 模式（ANSI 模式 2）。KAM 会应程序请求禁用键盘
    \\输入。该特性并不常见，不建议启用。此处不再进一步说明：需要 KAM 的人自然知道自己
    \\需要它；若不确定是否需要 KAM，那就是不需要。
;

pub const @"vt-window-resize-allowed" =
    \\若为 true，允许运行中的程序通过 xterm 的 `CSI 8 ; rows ; columns t` 转义序列调整
    \\窗口尺寸。某个参数为 0 或省略时，保持该维度的当前尺寸。小于 40 列 × 10 行的尺寸会被
    \\提升到该值，防止程序把窗口缩小以隐藏其输出。
    \\
    \\以下情况会忽略该请求：终端位于分屏中、位于含多个标签页的窗口中、位于快速终端中，
    \\或窗口尺寸由窗口管理器控制（例如全屏、最大化或平铺）。超出屏幕的尺寸会被钳制到
    \\屏幕大小。
    \\
    \\默认禁用，因为该功能允许任意程序（包括运行在远程主机上的程序）改变窗口尺寸。
    \\
    \\自 1.4.0 起可用。
;

pub const @"vt-xt-checksum-extension" =
    \\DECRQCRA（参见 `vt-xt-checksum-report`）所报告校验和的计算方式。该值是终端重置后
    \\使用的计算方式，对应 xterm 的 `checksumExtension` 资源。运行中的程序可通过
    \\XTCHECKSUM（`CSI Ps # y`）修改它，直到下一次重置。默认采用真实 DEC 终端的计算方式。
    \\
    \\可选值：
    \\
    \\  * `negate` - 报告取负后的总和，与 DEC 终端一致。
    \\
    \\  * `attributes` - 将粗体、下划线、闪烁、反色、隐藏与保护属性计入每个单元格的值。
    \\
    \\  * `trim` - 除区域内第一个单元格外，忽略普通空格。
    \\
    \\  * `undrawn` - 将从未写入过的单元格按空格计入，而不是跳过。
    \\
    \\  * `full` - 使用每个单元格的完整码点，而不是 DEC 的 8 位值。
    \\
    \\在取值前加 `no-` 前缀可禁用该项。例如 esctest 以 `--xterm-checksum` 运行时期望
    \\`no-negate,no-attributes,no-trim,full`，即 xterm 的 `checksumExtension: 23`。
    \\
    \\xterm 资源各位的含义见其
    \\[man 手册](https://github.com/ThomasDickey/xterm-snapshots/blob/xterm-411/xterm.man#L2870-L2896)
    \\与[控制序列文档](https://github.com/ThomasDickey/xterm-snapshots/blob/xterm-411/ctlseqs.ms#L2562-L2569)；
    \\当这些文档与 xterm 的
    \\[实现](https://github.com/ThomasDickey/xterm-snapshots/blob/xterm-411/screen.c#L3162-L3290)
    \\不一致时，Ghostty 以实现为准。文档称第 3 位用于忽略从未写入过的单元格，但 xterm
    \\默认即跳过这些单元格，设置该位后反而将其按空格计入，即此处的 `undrawn`。文档还列出了
    \\xterm 并未实现的第 5 位。
    \\
    \\自 1.4.0 起可用。
;

pub const @"vt-xt-checksum-report" =
    \\启用或禁用校验和报告（DECRQCRA，`CSI Pi ; Pg ; Pt ; Pl ; Pb ; Pr * y`）。该转义
    \\序列允许运行中的程序请求屏幕某一区域的校验和，终端测试套件用它检查屏幕内容。
    \\
    \\默认禁用，因为程序可以逐个单元格请求校验和，从而读回屏幕上的全部内容，包括其他
    \\程序的输出。
    \\
    \\禁用期间，用于修改校验和计算方式的 XTCHECKSUM（`CSI Ps # y`）同样会被忽略。
    \\
    \\自 1.4.0 起可用。
;

pub const @"wait-after-command" =
    \\若为 true，命令退出后仍保持终端打开。通常运行中的命令（例如 shell）退出时，终端
    \\窗口会随之关闭。该项为 true 时，终端窗口会一直保持打开，直到接收到任意按键。
    \\
    \\该配置主要用于脚本或调试。
;

pub const @"window-colorspace" =
    \\解释终端颜色时所使用的色彩空间。“终端颜色”指配置中指定的颜色，以及由直接色 SGR
    \\序列产生的颜色。
    \\
    \\有效值：
    \\
    \\  * `srgb` - 在 sRGB 色彩空间中解释颜色。这是默认值。
    \\  * `display-p3` - 在 Display P3 色彩空间中解释颜色。
    \\
    \\该设置目前仅在 macOS 上受支持。
;

pub const @"window-decoration" =
    \\配置对窗口装饰的偏好。该设置表达的是一种 _偏好_，实际的操作系统、桌面环境、窗口
    \\管理器等可能覆盖该偏好。Ghostty 会尽力遵循该偏好，但并非总能做到。
    \\
    \\有效值：
    \\
    \\ * `none`
    \\
    \\   禁用全部窗口装饰，不显示标题栏、边框等。在 macOS 上这还会禁用标签页（由系统
    \\   强制）。
    \\
    \\ * `auto`
    \\
    \\   根据检测到的当前操作系统与桌面环境偏好，自动选择客户端侧或服务端侧装饰。该选项
    \\   通常能让 Ghostty 在所用桌面上看起来最“原生”。
    \\
    \\ * `client`
    \\
    \\   优先使用客户端侧装饰。
    \\
    \\   自 1.1.0 起可用。
    \\
    \\ * `server`
    \\
    \\   优先使用服务端侧装饰。该值只在使用 GTK 的 Linux 上有意义，适用于 X11，或运行
    \\   在支持 `org_kde_kwin_server_decoration` 协议的合成器上的 Wayland（例如 KDE
    \\   Plasma，实际上几乎所有非 GNOME 桌面都支持该协议）。
    \\
    \\   若设为 `server` 但环境不支持服务端侧装饰，则改用客户端侧装饰。
    \\
    \\   自 1.1.0 起可用。
    \\
    \\默认值为 `auto`。
    \\
    \\出于向后兼容与便利考虑，该设置也接受布尔值 true 和 false。设为 `true` 等价于
    \\`auto`，设为 `false` 等价于 `none`。这对主要使用不区分客户端侧与服务端侧装饰的
    \\系统（例如 macOS 和 Windows）的用户较为方便。
    \\
    \\可用 "toggle_window_decorations" 快捷键动作创建一个在运行时切换该设置的快捷键。
    \\
    \\macOS：若只想隐藏标题栏而保留原生窗口边框和圆角，请改用
    \\       `macos-titlebar-style = hidden`。
;

pub const @"window-height" =
    \\窗口的初始尺寸。该尺寸默认以终端网格单元为单位。两个值都设置后才会生效，若只设置
    \\其中一个则会被忽略。
    \\
    \\目前尚不支持以像素指定尺寸，后续变更可能会支持。若未指定，应用运行时会自行决定
    \\某个默认尺寸。
    \\
    \\注意，窗口管理器可能对尺寸施加限制或直接覆盖尺寸。例如平铺式窗口管理器可能强制
    \\窗口取特定尺寸以适配其网格。对此 Ghostty 无能为力，但会尽力而为。
    \\
    \\大于屏幕尺寸的取值会被钳制到屏幕尺寸，可借此实现默认最大化的窗口尺寸。
    \\
    \\该配置不影响新建的标签页、分屏或其他嵌套的终端元素，只影响任何新窗口的初始尺寸。
    \\更改该值不会改变已创建窗口的尺寸，它只用于初始尺寸。
    \\
    \\缺陷：在使用 GTK 的 Linux 上，计算窗口尺寸时未能正确计入窗口装饰，因此网格尺寸
    \\不会与该配置完全一致。若禁用了窗口装饰（参见 `window-decoration`），则该配置会
    \\按预期工作。
    \\
    \\不允许小于 10 列 × 4 行的窗口。
;

pub const @"window-inherit-font-size" =
    \\若为 true，新建窗口和标签页会继承此前聚焦窗口的字号。若此前没有聚焦过任何窗口，则
    \\使用默认字号。若为 false，则使用配置项 `font-size` 中指定的默认字号。
;

pub const @"window-inherit-working-directory" =
    \\若为 true，新建窗口会继承此前聚焦窗口的工作目录。若此前没有聚焦过任何窗口，则使用
    \\默认工作目录（即 `working-directory` 选项）。
;

pub const @"window-new-tab-position" =
    \\新建标签页的位置。有效值：
    \\
    \\  * `current` - 把新标签页插入到当前聚焦标签页之后；若没有聚焦的标签页，则插入
    \\    到末尾。
    \\
    \\  * `end` - 把新标签页插入到标签页列表末尾。
;

pub const @"window-padding-balance" =
    \\视口尺寸通常无法被单元格尺寸整除。此时列末与最后一行下方可能残留额外的内边距。
    \\若该项为 `true`，这些额外内边距会在四条边之间自动均衡，以减小某一侧的失衡。若为
    \\`false`，左上角的网格单元会始终紧贴边缘，除其他 `window-padding` 选项所指定的
    \\内边距外没有额外留白。
    \\
    \\若其他 `window-padding` 字段已设置且该项为 `true`，两者仍会同时生效：先应用其他
    \\内边距——这可能影响实际存在多少个网格单元——最后再应用该均衡处理，以在给定视口
    \\尺寸与网格单元尺寸下平衡内边距。
    \\
    \\有效值为：
    \\
    \\* `false` - 不做任何均衡。
    \\* `true` - 均衡内边距，但对顶部内边距设上限，以免第一行上方留白过多。多出的部分
    \\  会挪到底部。
    \\* `equal` - 在四条边上完全均等地均衡内边距，不对顶部内边距设上限。
    \\  （自 1.4.0 起可用）
;

pub const @"window-padding-color" =
    \\窗口内边距区域的颜色。有效值为：
    \\
    \\* `background` - 使用 `background` 中指定的背景色。
    \\* `extend` - 延伸最邻近网格单元的背景色。
    \\* `extend-always` - 与 "extend" 相同，但始终延伸，不应用下文所述那些会禁用延伸的
    \\  启发式判断。
    \\
    \\"extend" 在某些场景下会被禁用。在主屏幕类程序中（即非 Neovim 之类的程序），若满足
    \\下列任一条件，颜色不会在垂直方向延伸：
    \\
    \\* 最邻近的一行中存在使用默认背景色的单元格。其考虑是，此时默认背景色作为内边距
    \\  颜色看起来就很合适。
    \\* 最邻近的一行是提示符行（需要 shell 集成）。其考虑是，提示符常包含 powerline
    \\  字形，延伸后观感不佳。
    \\* 最邻近的一行包含完全贴合的 powerline 字符，这类字符延伸后观感不佳。
;

pub const @"window-padding-x" =
    \\窗口水平内边距。该配置在终端单元格与窗口左右边界之间添加内边距。取值以磅为单位，
    \\因此会按屏幕 DPI 适当缩放。
    \\
    \\若该值设得过大，屏幕将什么也渲染不出来，因为网格会被内边距完全挤压。取一个合理
    \\的值是用户自己的责任。若取值不合理，日志中会出现一条警告。
    \\
    \\在运行时更改该配置只会影响新建的终端，即新窗口、新标签页等。
    \\
    \\要为左右设置不同的内边距，可用逗号分隔两个数值。例如 `window-padding-x = 2,4`
    \\会把左内边距设为 2、右内边距设为 4。若希望左右取值相同，可只写一个值，例如
    \\`window-padding-x = 2` 会把左右内边距都设为 2。
;

pub const @"window-padding-y" =
    \\窗口垂直内边距。该配置在终端单元格与窗口上下边界之间添加内边距。取值以磅为单位，
    \\因此会按屏幕 DPI 适当缩放。
    \\
    \\若该值设得过大，屏幕将什么也渲染不出来，因为网格会被内边距完全挤压。取一个合理
    \\的值是用户自己的责任。若取值不合理，日志中会出现一条警告。
    \\
    \\在运行时更改该配置只会影响新建的终端，即新窗口、新标签页等。
    \\
    \\要为上下设置不同的内边距，可用逗号分隔两个数值。例如 `window-padding-y = 2,4`
    \\会把上内边距设为 2、下内边距设为 4。若希望上下取值相同，可只写一个值，例如
    \\`window-padding-y = 2` 会把上下内边距都设为 2。
;

pub const @"window-position-x" =
    \\窗口的初始位置。该位置以像素为单位，相对于主显示器的左上角。两个值都设置后才会
    \\生效，若只设置其中一个则会被忽略。
    \\
    \\注意，窗口管理器可能对位置施加限制或直接覆盖位置。例如平铺式窗口管理器可能强制
    \\窗口取特定位置以适配其网格。对此 Ghostty 无能为力，但会尽力而为。
    \\
    \\另请注意，负值同样取决于操作系统与窗口管理器，有些窗口管理器可能不允许把窗口放到
    \\屏幕外。
    \\
    \\无效位置的处理方式因运行时而异，但通常会被钳制到最接近的有效位置。
    \\
    \\在 macOS 上，窗口位置相对于可见屏幕区域的左上角。这意味着若菜单栏可见，窗口会被
    \\放置在菜单栏下方。
    \\
    \\注意：该配置仅在 macOS 上受支持。GTK 运行时不支持设置窗口位置，因为窗口只能在
    \\X11 中自行定位，Wayland 中不允许。
;

pub const @"window-save-state" =
    \\是否启用窗口状态的保存与恢复。窗口状态包括位置、尺寸、标签页、分屏等。部分窗口
    \\状态需要 shell 集成才能保留，例如工作目录。更多信息参见 `shell-integration`。
    \\
    \\该配置有三个有效值：
    \\
    \\  * `default` 使用系统默认行为。在 macOS 上，只有应用被强制终止，或在“系统设置”
    \\    中做了全局配置时，才会保存状态。
    \\
    \\  * `never` 从不保存窗口状态。
    \\
    \\  * `always` 每次退出 Ghostty 时都保存窗口状态。
    \\
    \\若在 Ghostty 未运行时把该值改为 `never`，下次启动 Ghostty **不会** 恢复窗口状态。
    \\
    \\若在 Ghostty 未运行时把该值改为 `default`，且上次退出保存过状态，则下次启动
    \\Ghostty 仍会恢复窗口状态。这是因为 Ghostty 无法得知上次退出是否属于强制保存
    \\（macOS 不提供该信息）。
    \\
    \\若在 Ghostty 未运行时把该值改为会保存窗口状态的取值，此前的窗口状态不会被恢复，
    \\因为 Ghostty 只在启用该项时才会在退出时保存状态。
    \\
    \\默认值为 `default`。
    \\
    \\该配置目前仅在 macOS 上受支持，在 Linux 上无效。
;

pub const @"window-show-tab-bar" =
    \\是否显示标签栏。
    \\
    \\有效值：
    \\
    \\ - `always`
    \\
    \\   始终显示标签栏，即使只有一个标签页。
    \\
    \\   自 1.2.0 起可用。
    \\
    \\ - `auto` *（默认值）*
    \\
    \\   自动显示与隐藏标签栏。仅当存在两个或更多标签页时才显示标签栏。
    \\
    \\ - `never`
    \\
    \\   从不显示标签栏。此时只能通过标签页总览或快捷键动作访问标签页。
    \\
    \\目前仅在 Linux（GTK）上受支持。
;

pub const @"window-step-resize" =
    \\按聚焦界面单元格尺寸的离散步长调整窗口大小。若禁用该项，界面按像素步长调整大小。
    \\目前仅在 macOS 上受支持。
;

pub const @"window-subtitle" =
    \\显示在窗口副标题处的文本。有效值：
    \\
    \\  * `false` - 禁用副标题。
    \\  * `working-directory` - 把副标题设为该界面的工作目录。
    \\
    \\该功能仅在 GTK 上受支持。
    \\
    \\自 1.1.0 起可用。
;

pub const @"window-theme" =
    \\窗口所使用的主题。有效值：
    \\
    \\  * `auto` - 根据所配置的终端背景色判定主题。若 "theme" 配置分别设置了浅色与深色
    \\     主题，则该值无效，此时 "auto" 的行为等同于 "system"。
    \\  * `system` - 使用系统主题。
    \\  * `light` - 无论系统主题为何，都使用浅色主题。
    \\  * `dark` - 无论系统主题为何，都使用深色主题。
    \\  * `ghostty` - 使用 Ghostty 配置中指定的背景色与前景色。该值仅在 Linux 构建中
    \\    受支持。
    \\
    \\在 macOS 上，若 `macos-titlebar-style` 为 `tabs` 或 `transparent`，窗口主题会
    \\根据终端背景色的明度自动设定。这只作用于终端窗口，该设置对 Ghostty 中的非终端
    \\窗口仍然有效。
    \\
    \\该配置目前仅在 macOS 和 Linux 上受支持。
;

pub const @"window-title-font-family" =
    \\用于应用窗口标题与标签页标题的字体。
    \\
    \\若该项未设置，将使用系统默认字体。
    \\
    \\注意：可以使用系统上的任意字体，该字体不必是等宽字体。
    \\
    \\在 macOS 上自 1.0.0 起可用，在 GTK 上自 1.1.0 起可用。
;

pub const @"window-titlebar-background" =
    \\窗口标题栏的背景色。仅当 window-theme 设为 ghostty 时才生效。目前仅在 GTK 应用
    \\运行时中受支持。
    \\
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
;

pub const @"window-titlebar-foreground" =
    \\窗口标题栏的前景色。仅当 window-theme 设为 ghostty 时才生效。目前仅在 GTK 应用
    \\运行时中受支持。
    \\
    \\指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
;

pub const @"window-vsync" =
    \\将渲染与屏幕刷新率同步。设为 true 可最大程度减少画面撕裂并使重绘与屏幕对齐，但
    \\可能带来输入延迟。设为 false 可最大化重绘频率，但可能出现撕裂，且在高负载下会
    \\占用更多 CPU 与电量。
    \\
    \\默认值为 true，因为在 macOS 上不同步的渲染可能引发内核崩溃（macOS 14.4+），并在
    \\通过 DisplayLink 等硬件连接外接显示器时引发性能问题。若希望把输入延迟降到最低，
    \\可在了解上述风险的前提下设为 false。
    \\
    \\在运行时更改该值只会影响新建的终端。
    \\
    \\该设置目前仅在 macOS 上受支持。
;

pub const @"working-directory" =
    \\启动命令后要切换到的目录。
    \\
    \\该设置的优先级低于 `window-inherit-working-directory`。若同一进程中已存在先前的
    \\Ghostty 终端，则以 `window-inherit-working-directory` 为准；否则使用该设置。
    \\通常该设置只对第一个窗口起作用。
    \\
    \\除下列特殊场景外，默认值为 `inherit`。在 macOS 上，若 Ghostty 能检测到自己是由
    \\launchd（双击）或 `open` 启动的，则默认值为 `home`。在使用 GTK 的 Linux 上，
    \\若 Ghostty 能检测到自己是由桌面启动器启动的，则默认值为 `home`。
    \\
    \\该值必须是绝对路径、以 `~/` 开头的路径（波浪号会展开为用户主目录），或下列特殊
    \\值之一：
    \\
    \\  * `home` - 执行用户的主目录。
    \\
    \\  * `inherit` - 启动进程的工作目录。
;

pub const @"x11-instance-name" =
    \\该配置控制在 X11 环境中运行时 `WM_CLASS` 属性的 instance name 字段，在其他环境
    \\下无效。
    \\
    \\默认值为 `ghostty`。
    \\
    \\该配置仅影响 GTK 构建。
;
