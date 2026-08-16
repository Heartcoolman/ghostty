/// Config is the main config struct. These fields map directly to the
/// CLI flag names hence we use a lot of `@""` syntax to support hyphens.

// Pandoc is used to automatically generate manual pages and other forms of
// documentation, so documentation comments on fields in the Config struct
// should use Pandoc's flavor of Markdown.
//
// For a reference to Pandoc's Markdown see their [online
// manual.](https://pandoc.org/MANUAL.html#pandocs-markdown)

const Config = @This();

const std = @import("std");
const builtin = @import("builtin");
const build_config = @import("../build_config.zig");
const assert = @import("../quirks.zig").inlineAssert;
const Allocator = std.mem.Allocator;
const ArenaAllocator = std.heap.ArenaAllocator;
const global = @import("../global.zig");
const deepEqual = @import("../datastruct/comparison.zig").deepEqual;
const fontpkg = @import("../font/main.zig");
const inputpkg = @import("../input.zig");
const internal_os = @import("../os/main.zig");
const cli = @import("../cli.zig");

const conditional = @import("conditional.zig");
const Conditional = conditional.Conditional;
const file_load = @import("file_load.zig");
const formatterpkg = @import("formatter.zig");
const themepkg = @import("theme.zig");
const url = @import("url.zig");
pub const Key = @import("key.zig").Key;
const MetricModifier = fontpkg.Metrics.Modifier;
const help_strings = @import("help_strings");
pub const Command = @import("command.zig").Command;
const RepeatableReadableIO = @import("io.zig").RepeatableReadableIO;
const RepeatableStringMap = @import("RepeatableStringMap.zig");
pub const Path = @import("path.zig").Path;
pub const RepeatablePath = @import("path.zig").RepeatablePath;
const ClipboardCodepointMap = @import("ClipboardCodepointMap.zig");
const KeyRemapSet = @import("../input/key_mods.zig").RemapSet;
pub const WindowPaddingBalance = @import("../renderer/size.zig").PaddingBalance;
const string = @import("string.zig");
const Limit = @import("limit.zig").Limit;

// We do this instead of importing all of terminal/main.zig to
// limit the dependency graph. This is important because some things
// like the `ghostty-build-data` binary depend on the Config but don't
// want to include all the other stuff.
const terminal = struct {
    const CursorStyle = @import("../terminal/cursor.zig").Style;
    const color = @import("../terminal/color.zig");
    const selection_codepoints = @import("../terminal/selection_codepoints.zig");
    const style = @import("../terminal/style.zig");
};

const log = std.log.scoped(.config);

/// Used on Unixes for some defaults.
const c = @cImport({
    @cInclude("unistd.h");
});

pub const compatibility = std.StaticStringMap(
    cli.CompatibilityHandler(Config),
).initComptime(&.{
    // Ghostty 1.1 introduced background-blur support for Linux which
    // doesn't support a specific radius value. The renaming is to let
    // one field be used for both platforms (macOS retained the ability
    // to set a radius).
    .{ "background-blur-radius", cli.compatibilityRenamed(Config, "background-blur") },

    // Ghostty 1.2 renamed all our adw options to gtk because we now have
    // a hard dependency on libadwaita.
    .{ "adw-toolbar-style", cli.compatibilityRenamed(Config, "gtk-toolbar-style") },

    // Ghostty 1.2 removed the `hidden` value from `gtk-tabs-location` and
    // moved it to `window-show-tab-bar`.
    .{ "gtk-tabs-location", compatGtkTabsLocation },

    // Ghostty 1.2 lets you set `cell-foreground` and `cell-background`
    // to match the cell foreground and background colors, respectively.
    // This can be used with `cursor-color` and `cursor-text` to recreate
    // this behavior. This applies to selection too.
    .{ "cursor-invert-fg-bg", compatCursorInvertFgBg },
    .{ "selection-invert-fg-bg", compatSelectionInvertFgBg },

    // Ghostty 1.2 merged `bold-is-bright` into the new `bold-color`
    // by setting the value to "bright".
    .{ "bold-is-bright", compatBoldIsBright },

    // Ghostty 1.2 removed the "desktop" option and renamed it to "detect".
    // The semantics also changed slightly but this is the correct mapping.
    .{ "gtk-single-instance", compatGtkSingleInstance },

    // Ghostty 1.3 rename the "window" option to "new-window".
    // See: https://github.com/ghostty-org/ghostty/pull/9764
    .{ "macos-dock-drop-behavior", compatMacOSDockDropBehavior },

    // Ghostty 1.4 renamed `scrollback-limit` to `scrollback-limit-bytes`
    // when `scrollback-limit-lines` was added so the units are explicit.
    .{ "scrollback-limit", cli.compatibilityRenamed(Config, "scrollback-limit-bytes") },
});

/// 将 Ghostty 图形界面的语言设置为系统默认语言以外的语言。例如：
///
///     language = de
///
/// 会强制 Ghostty 图形界面中的文本使用德语，而非系统默认语言。
///
/// 该设置不影响在 Ghostty _内部_ 运行的程序所使用的语言，那些程序仍会使用系统
/// 默认语言。Ghostty 中还有许多非图形界面元素未被翻译，该设置对它们同样无效。
///
/// 警告：该设置无法在运行时重新加载。要更改语言，必须完全重启 Ghostty。
///
/// 仅限 GTK。
/// 自 1.3.0 起可用。
language: ?[:0]const u8 = null,

/// 要使用的字体族。
///
/// 可以用以下命令生成有效取值的列表：
///
///     ghostty +list-fonts
///
/// 该配置可重复多次，用于指定主字体缺少所需码位时的备选回退字体。这在处理多语言、
/// 符号字体等场景下尤为有用。
///
/// 关于 emoji 的说明：在 macOS 上 Ghostty 默认始终使用 Apple Color Emoji，
/// 在 Linux 上则始终使用 Noto Emoji。若要改变该行为，可在此指定一个包含 emoji
/// 字形的字体族。
///
/// 各具体样式（粗体、斜体、粗斜体）无需显式设置。若某个样式未设置，Ghostty 会
/// 在常规样式（font-family）中查找对应的样式变体；若找不到样式变体，则使用常规
/// 样式。这样可避免仅为获得粗体之类的样式而回退到另一个字体族。即使显式为某个
/// 样式指定了字体族，该规则同样适用：例如设置了 `font-family-bold = FooBar`
/// 但找不到 “FooBar”，Ghostty 会在粗体样式下使用 `font-family` 所设置的字体。
///
/// 最后，不受支持的样式可能会被合成。例如某字体没有斜体样式且未指定替代的斜体
/// 字体时，Ghostty 会对常规样式施加倾斜来合成斜体。若要禁用这些合成样式，可使用
/// 下文说明的 `font-style` 系列配置。
///
/// 使用 `font-style` 系列配置可以完全禁用某个样式。详见 `font-style` 的说明。
///
/// 若希望覆盖此前设置的值而非追加回退字体，可将取值指定为 `""`（空字符串）以重置
/// 列表，然后再设置新值。例如：
///
///     font-family = ""
///     font-family = "My Favorite Font"
///
/// 以 CLI 参数形式设置其中任意一项时，会自动清除配置文件中已设置的值，因此无需在
/// 设置新值前先指定 `--font-family=""`。只有在配置文件中需要清除此前配置文件设置的
/// 值，或在 CLI 上需要清除 CLI 上设置的值时，才需要显式指定。
@"font-family": RepeatableString = .{},
@"font-family-bold": RepeatableString = .{},
@"font-family-italic": RepeatableString = .{},
@"font-family-bold-italic": RepeatableString = .{},

/// 为各类终端字体样式指定所用的具名字体样式。查找依据是字体自身声明的样式字符串，
/// 例如 “Iosevka Heavy” 的样式为 “Heavy”。
///
/// 这些字段也可用于完全禁用某个字体样式：若将下列配置的值设为字面量 `false`，
/// 该字体样式即被禁用。当终端中运行的程序请求一个已禁用的字体样式时，将改用常规
/// 字体样式。
///
/// 只有在对应的 font-family 也已指定时，这些设置才有效。若未指定 font-family，
/// 则 font-style 会被忽略，除非是用于禁用该字体样式。
@"font-style": FontStyle = .{ .default = {} },
@"font-style-bold": FontStyle = .{ .default = {} },
@"font-style-italic": FontStyle = .{ .default = {} },
@"font-style-bold-italic": FontStyle = .{ .default = {} },

/// 控制当所指定的 font-family 中不存在所请求的样式时，Ghostty 是否合成该样式。
///
/// Ghostty 可以在字体缺少特定样式时合成粗体、斜体和粗斜体。粗体通过为字形描绘
/// 不同粗细的轮廓实现，斜体通过对字形施加倾斜实现，粗斜体则同时应用两者。
///
/// 合成样式并不完美，通常不如字体原生具备的样式美观，但可以在字体缺少该样式时
/// 提供带样式的文本。
///
/// 将其设为 "false" 或 "true" 可完全禁用或启用合成样式。也可以用 "no-bold"、
/// "no-italic" 和 "no-bold-italic" 禁用特定样式，多个样式之间用逗号分隔，
/// 例如 "no-bold,no-italic"。
///
/// 可用的样式键为：`bold`、`italic`、`bold-italic`。
///
/// 若合成样式被禁用，则在所请求的样式不可用时改用常规样式。若字体本身具备所请求的
/// 样式，则直接使用该字体，因为此时样式并非合成而来。
///
/// 警告：一个常见错误是禁用了 `bold` 或 `italic` 却未禁用 `bold-italic`。
/// 仅禁用 `bold` 或 `italic` 并不会禁用 `bold-italic` 样式中的任何一部分。
/// 若要禁用 `bold-italic`，必须显式禁用它，且无法只禁用其中一部分。
///
/// 默认启用合成样式。
@"font-synthetic-style": FontSyntheticStyle = .{},

/// 应用字体特性。要启用多个字体特性，可重复该配置多次，或使用逗号分隔的特性设置
/// 列表。
///
/// 特性设置的语法如下，其中 `feat` 表示一个特性：
///
///   * 启用特性可写作 `feat`、`+feat`、`feat on`、`feat=1`。
///   * 禁用特性可写作 `-feat`、`feat off`、`feat=0`。
///   * 设置特性取值可写作 `feat=2`、`feat = 3`、`feat 4`。
///   * 特性名可用引号包裹，因此该配置在语法上与 CSS 的 `font-feature-settings`
///     属性兼容。
///
/// 语法较为宽松，但无效的设置会被静默忽略。
///
/// 字体特性会应用于 Ghostty 渲染的所有字体。后续增强会支持针对特定字形集设置。
///
/// 要禁用编程连字，请使用 `-calt`，这是编程连字的常用特性名。要了解字体具备哪些
/// 特性及其作用，可使用 [fontdrop.info](https://fontdrop.info) 之类的字体检查工具。
///
/// 要大体上禁用多数连字，请使用 `-calt, -liga, -dlig`。
@"font-feature": RepeatableString = .{},

/// 以磅为单位的字号。该值可以不是整数，实际会选取最接近的整数像素尺寸。若使用
/// 高 DPI 显示器且 1pt = 2px，则可通过指定半磅值得到奇数像素尺寸。
///
/// 例如：13.5pt @ 2px/pt = 27px
///
/// 在运行时更改该配置，只会影响未曾手动调整过字号的现有终端（例如未放大或缩小过
/// 字号的终端）。手动调整过字号的终端会保留其手动调整后的尺寸。除此之外，现有终端
/// 的字号会在重新加载配置时更新。
///
/// 在使用 GTK 的 Linux 上，字号会同时按显示器整体缩放系数和文本专用缩放系数进行
/// 缩放，这些系数通常由桌面环境管理（例如 GNOME 的显示缩放与大号文本设置）。
@"font-size": f32 = switch (builtin.os.tag) {
    // On macOS we default a little bigger since this tends to look better. This
    // is purely subjective but this is easy to modify.
    .macos => 13,
    else => 12,
},

/// 可重复的配置，用于为可变字体设置一个或多个字体变体值。可变字体是单个字体文件，
/// 文件名通常以 `-VF.ttf` 或 `-VF.otf` 结尾，其中包含一个或多个可配置的轴，用于
/// 控制字重、倾斜等属性。并非所有字体都支持变体，只有明确声明为可变字体的字体
/// 才有效。
///
/// 格式为 `id=value`，其中 `id` 是轴标识符。轴标识符始终是 4 个字符的字符串，
/// 例如 `wght`。要获取受支持的轴列表，请查阅字体文档或使用字体检查工具。
///
/// 无效的标识符和取值通常会被忽略。例如某字体只支持 100 到 700 的字重，设置
/// `wght=800` 不会产生任何效果（也不会被钳制到 700）。必须查阅字体文档以了解
/// 其支持的取值范围。
///
/// 常见的轴有：`wght`（字重）、`slnt`（倾斜）、`ital`（斜体）、`opsz`（视觉尺寸）、
/// `wdth`（宽度）、`GRAD`（梯度）等。
@"font-variation": RepeatableFontVariation = .{},
@"font-variation-bold": RepeatableFontVariation = .{},
@"font-variation-italic": RepeatableFontVariation = .{},
@"font-variation-bold-italic": RepeatableFontVariation = .{},

/// 强制将某个或某段范围的 Unicode 码位映射到指定的具名字体。当需要支持特殊符号，
/// 或希望使用在特定字体下渲染效果更好的字形时，该配置很有用。
///
/// 语法为 `codepoint=fontname`，其中 `codepoint` 是单个码位或一段范围。码位必须
/// 写成完整的 Unicode 十六进制值，例如 `U+ABCD`；码位范围写作 `U+ABCD-U+DEFG`。
/// 同一字体可用逗号分隔多个范围，例如 `U+ABCD-U+DEFG,U+1234-U+5678=fontname`。
/// 字体名与 `font-family` 所用的取值相同。
///
/// 该配置可重复多次，以指定多组码位映射。
///
/// 在运行时更改该配置只会影响新建的终端，即新窗口、新标签页等。
@"font-codepoint-map": RepeatableCodepointMap = .{},

/// 将特定 Unicode 码位映射为替换值，在复制文本到剪贴板时生效。
///
/// 该配置可在将终端内容复制到剪贴板时，把特定 Unicode 字符替换为其他字符或字符串。
/// 这对于把终端特殊符号转换为兼容性更好的字符、便于粘贴到其他应用中很有用。
///
/// 语法与 `font-codepoint-map` 类似：
/// - 单个码位：`U+1234=U+ABCD` 或 `U+1234=replacement_text`
/// - 码位范围：`U+1234-U+5678=U+ABCD`
///
/// 示例：
/// - `clipboard-codepoint-map = U+2500=U+002D`（制表符水平线 → 连字符）
/// - `clipboard-codepoint-map = U+2502=U+007C`（制表符竖线 → 竖线符）
/// - `clipboard-codepoint-map = U+03A3=SUM`（希腊字母 sigma → "SUM"）
///
/// 该配置可重复多次，以指定多组映射。范围重叠时，靠后的条目优先。
///
/// 注意：该配置仅作用于文本复制操作，不影响 URL 复制。
@"clipboard-codepoint-map": RepeatableClipboardCodepointMap = .{},

/// 在受支持时以更粗的笔画绘制字体。
/// 目前仅在 macOS 上受支持。
@"font-thicken": bool = false,

/// 启用 `font-thicken` 时的加粗强度。
///
/// 有效值为 `0` 到 `255` 之间的整数。`0` 并不表示 *不* 加粗，而是表示可用的最轻
/// 加粗程度。
///
/// 当 `font-thicken` 设为 `false` 时该配置无效。
///
/// 目前仅在 macOS 上受支持。
@"font-thicken-strength": u8 = 255,

/// 将字体整形拆分为多个 run 的断点位置。
///
/// “run” 指一段被整体整形的连续文本。“整形”是把文本（码位）转换为字形（可渲染字符）
/// 的过程，连字等效果正是由此形成。例如某编程字体会把 "!=" 合成为单个字形，那么它
/// 必须在同一个 run 中看到相邻的 "!" 与 "="。当 run 被拆断时，两侧文本会被分别整形。
/// 沿用上例，若 "!" 位于某个 run 的末尾而 "=" 位于下一个 run 的开头，连字便不会形成。
///
/// Ghostty 会在某些位置拆断 run，以提升可读性或易用性。例如 Ghostty 默认会在光标
/// 所在处拆断 run，使文本编辑时能看到单个字符而非连字。该配置用于调整这一行为。
///
/// 用逗号组合多个取值可同时设置多个选项。在选项前加 "no-" 前缀表示禁用。启用与禁用
/// 可以同时进行。
///
/// 可用选项：
///
///   * `cursor` - 在光标处拆断 run。
///
/// 自 1.2.0 起可用。
@"font-shaping-break": FontShapingBreak = .{},

/// 执行 alpha 混合时使用的色彩空间。
///
/// 该配置影响文本以及任何带透明度的图像的外观。此外，自定义着色器接收到的颜色也
/// 处于所配置的色彩空间中。
///
/// 在 macOS 上默认值为 `native`，在其他所有平台上默认值为 `linear-corrected`。
///
/// 有效值：
///
/// * `native` - 在操作系统的原生色彩空间中执行 alpha 混合。在 macOS 上对应
///   Display P3，在 Linux 上为 sRGB。
///
/// * `linear` - 在线性空间中执行 alpha 混合。这可消除文本边缘的变暗瑕疵——在某些
///   颜色组合（如红/绿）下该瑕疵非常明显——但会使深色文本显得比正常细得多，浅色
///   文本则显得粗得多。该做法有时也称为“伽马校正”。
///
/// * `linear-corrected` - 与 `linear` 相同，但对文本施加了一步校正，使其外观与
///   `native` 几乎或完全一致，同时不带任何变暗瑕疵。
///
/// 自 1.1.0 起可用。
@"alpha-blending": AlphaBlending =
    if (builtin.os.tag == .macos)
        .native
    else
        .@"linear-corrected",

/// 以下这些配置用于调整由字体决定的各项度量。取值可以是整数（1、-1 等）或百分比
/// （20%、-15% 等）。两种情况下，取值都表示在原值基础上的变化量。
///
/// 例如取值 `1` 表示把该值增加 1，而不是把它设为字面量 1；取值 `20%` 表示把该值
/// 增加 20%，以此类推。
///
/// 这些取值几乎不做校验，因此错误的取值（例如 `-100%`）可能导致终端无法使用。请
/// 谨慎且合理地使用。
///
/// 部分取值会被钳制到最小值或最大值，这可能让人误以为某些取值被忽略了。例如许多
/// `*-thickness` 调整不能低于 1px。
///
/// `adjust-cell-height` 还有一些额外行为需要说明：
///
///   * 字体会在单元格中垂直居中。
///
///   * 光标尺寸与字体保持一致，但可通过 `adjust-cursor-height` 单独调整。
///
///   * Powerline 字形会随单元格高度一同调整，使状态栏之类的元素保持对齐。
@"adjust-cell-width": ?MetricModifier = null,
@"adjust-cell-height": ?MetricModifier = null,
/// 从单元格底部到文本基线的距离，以像素或百分比形式调整。
/// 增大该值使基线上移，减小该值使基线下移。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-font-baseline": ?MetricModifier = null,
/// 从单元格顶部到下划线顶部的距离，以像素或百分比形式调整。
/// 增大该值使下划线下移，减小该值使下划线上移。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-underline-position": ?MetricModifier = null,
/// 下划线的粗细，以像素为单位。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-underline-thickness": ?MetricModifier = null,
/// 从单元格顶部到删除线顶部的距离，以像素或百分比形式调整。
/// 增大该值使删除线下移，减小该值使删除线上移。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-strikethrough-position": ?MetricModifier = null,
/// 删除线的粗细，以像素或百分比形式调整。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-strikethrough-thickness": ?MetricModifier = null,
/// 从单元格顶部到上划线顶部的距离，以像素或百分比形式调整。
/// 增大该值使上划线下移，减小该值使上划线上移。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-overline-position": ?MetricModifier = null,
/// 上划线的粗细，以像素或百分比形式调整。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-overline-thickness": ?MetricModifier = null,
/// 竖线光标与空心矩形光标的粗细，以像素或百分比形式调整。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-cursor-thickness": ?MetricModifier = null,
/// 光标高度，以像素或百分比形式调整。目前适用于全部光标类型：竖线、实心矩形和
/// 空心矩形。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-cursor-height": ?MetricModifier = null,
/// 制表符（box drawing）字符的粗细，以像素或百分比形式调整。
/// 参见 `adjust-cell-width` 中关于调整值的说明。
@"adjust-box-thickness": ?MetricModifier = null,
/// Nerd Font 图标最大高度的调整量，以像素或百分比形式给出。
///
/// 正值（负值）会增大（减小）图标的最大高度。该调整对各图标的影响未必一致：具体
/// 取决于图标的默认尺寸是否受高度约束，而这又取决于图标与主字体各自的宽高比。
///
/// 某些为制表绘图和终端图形设计的图标（例如 Powerline 符号）不受该选项影响。
///
/// 参见 `adjust-cell-width` 中关于调整值的说明。
///
/// 自 1.2.0 起可用。
@"adjust-icon-height": ?MetricModifier = null,

/// 计算字素簇单元格宽度所用的方法。默认值为 `unicode`，即依据 Unicode 标准判定
/// 字素宽度。这样能得到正确的字素宽度，但对于使用 `wcswidth` 等旧式方法的程序
/// （例如某些 shell），可能出现光标错位问题。
///
/// 有效值为：
///
/// * `legacy` - 使用 wcswidth 之类的旧式方法判定字素宽度。这样与旧式程序的兼容性
///   最好，但对肤色 emoji、非英文字符等特定字素可能得到错误的宽度。
///
///   之所以称为 “legacy” 而非更具体的名称，是因为其行为未作定义，我们希望保留
///   修改它的余地。例如现在或将来我们未必使用 libc 的 `wcswidth`。
///
/// * `unicode` - 依据 Unicode 标准判定字素宽度。
///
/// 若运行中的程序显式启用了终端模式 2027，则无论该配置为何都会强制使用 `unicode`
/// 宽度；当模式 2027 被重置后，该配置重新生效。
///
/// 该配置可在运行时更改，但不影响现有终端，只有新建终端会使用新配置。
@"grapheme-width-method": GraphemeWidthMethod = .unicode,

/// 要启用的 FreeType 加载标志。格式为以逗号分隔的标志列表。在标志前加 `no-` 前缀
/// 表示禁用该标志。省略的标志采用其默认值，因此不需要的标志必须显式禁用。也可以用
/// `true` 或 `false` 一次性开启或关闭全部标志。
///
/// 该配置只对使用 FreeType 的 Ghostty 构建生效，通常仅限 Linux 构建。macOS 使用
/// CoreText，没有与之对应的配置。
///
/// 可用标志：
///
///   * `hinting` - 启用或禁用微调（hinting）。默认启用。
///
///   * `force-autohint` - 始终使用 FreeType 的自动微调器，而非字体自带的微调器。
///     默认禁用。
///
///   * `monochrome` - 指示渲染器使用 1 位单色渲染。这会禁用抗锯齿，除非使用点阵
///     字体，否则效果通常不佳。默认禁用。
///
///   * `autohint` - 启用 FreeType 自动微调器。默认启用。
///
///   * `light` - 使用轻度微调风格，更好地保留字形形状。这是 GTK 应用中最常见的
///     设置，因此也是 Ghostty 的默认值。若启用了 `monochrome`，该标志无效。
///     默认启用。
///
/// 示例：`hinting`、`no-hinting`、`force-autohint`、`no-force-autohint`
@"freetype-load-flags": FreetypeLoadFlags = .{},

/// 要使用的主题。可以是内置主题名、自定义主题名，或自定义主题文件的绝对路径。
/// Ghostty 还支持为浅色和深色模式分别指定不同主题，各选项在下文说明。
///
/// 若主题是绝对路径，Ghostty 会尝试将该文件作为主题加载。若该文件不存在或无法
/// 访问，会记录一条错误，且不再搜索其他目录。
///
/// 若主题不是绝对路径，Ghostty 会在两个目录中搜索与主题同名的文件。在区分大小写的
/// 文件系统上，该搜索区分大小写。除绝对路径外，主题名中包含路径分隔符属于错误。
///
/// 第一个目录是 Ghostty 配置目录下的 `themes` 子目录，即 `$XDG_CONFIG_HOME/ghostty/themes`
/// 或 `~/.config/ghostty/themes`。
///
/// 第二个目录是 Ghostty 资源目录下的 `themes` 子目录。Ghostty 自带的大量主题会被
/// 安装到该目录：在 macOS 上位于 `Ghostty.app/Contents/Resources/ghostty/themes`
/// 目录，在 Linux 上位于 `share/ghostty/themes` 目录（取决于 Ghostty “share”
/// 目录的安装位置）。
///
/// 要查看可用主题列表，请运行 `ghostty +list-themes`。
///
/// 主题文件本身就是另一个 Ghostty 配置文件，语法与配置选项完全相同。主题可以设置
/// 任何有效的配置选项，因此请勿使用来源不可信的主题文件。内置主题均经过审核，只会
/// 设置安全的配置选项。
///
/// 有些选项不能在主题文件中设置，原因不言自明：主题文件不能设置 `theme` 或
/// `config-file`。在撰写本文时，若在主题文件中设置了这些选项，Ghostty 不会给出
/// 任何警告或错误，而是静默忽略。
///
/// 通过 background、foreground、palette 等额外指定的颜色会覆盖主题中设定的颜色。
///
/// 要为浅色和深色模式指定不同主题，请使用如下语法：`light:theme-name,dark:theme-name`。
/// 例如：`light:Rose Pine Dawn,dark:Rose Pine`。所有取值两侧的空白会被去除，浅色与
/// 深色的先后顺序无关紧要。采用该形式时，浅色与深色都必须指定。此时实际使用的主题
/// 取决于当前桌面环境的主题。
///
/// 浅色/深色主题切换目前有一些已知缺陷，将在后续更新中修复：
///
///   - macOS：切换主题时标题栏标签页样式不会更新。
theme: ?Theme = null,

/// 窗口的背景色。
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
background: Color = .{ .r = 0x28, .g = 0x2C, .b = 0x34 },

/// 窗口的前景色。
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
foreground: Color = .{ .r = 0xFF, .g = 0xFF, .b = 0xFF },

/// 终端的背景图片。
///
/// 取值应为指向 PNG 或 JPEG 文件的路径，其他图片格式尚不支持。
///
/// 背景图片目前按终端生效，而非按窗口生效。若大量使用分屏，背景图片会在各个分屏中
/// 重复出现。Ghostty 后续会改进这一点。
///
/// 警告：背景图片目前会按终端在显存中各存一份。对于足够大的图片，这可能导致内存
/// （尤其是显存）占用大幅增加。Ghostty 后续会通过在终端间共享图片纹理来解决该问题。
///
/// 自 1.2.0 起可用。
@"background-image": ?Path = null,

/// 背景图片的不透明度。
///
/// 该值相对于 `background-opacity` 的取值。
///
/// 取值为 `1.0`（默认值）时，背景图片会被叠放在整体背景色之上，随后合成结果再按
/// `background-opacity` 指定的不透明度进行调整。
///
/// 取值小于 `1.0` 时，背景图片会先与整体背景色混合，随后合成结果再按所配置的
/// `background-opacity` 进行调整。
///
/// 取值大于 `1.0` 时，背景图片的不透明度会高于整体背景色。例如所配置的
/// `background-opacity` 为 `0.5` 且 `background-image-opacity` 设为 `1.5`，
/// 则背景图片的最终不透明度为 `0.5 * 1.5 = 0.75`。
///
/// 自 1.2.0 起可用。
@"background-image-opacity": f32 = 1.0,

/// 背景图片的位置。
///
/// 有效值为：
///   * `top-left`
///   * `top-center`
///   * `top-right`
///   * `center-left`
///   * `center`
///   * `center-right`
///   * `bottom-left`
///   * `bottom-center`
///   * `bottom-right`
///
/// 默认值为 `center`。
///
/// 自 1.2.0 起可用。
@"background-image-position": BackgroundImagePosition = .center,

/// 背景图片的适配方式。
///
/// 有效值为：
///
///  * `contain`
///
///    保持宽高比，将背景图片缩放到仍能被终端完整容纳的最大尺寸，使整幅图片都可见。
///
///  * `cover`
///
///    保持宽高比，将背景图片缩放到能完全覆盖终端的最小尺寸。图片的一条或多条边缘
///    可能因此被终端边界裁掉。
///
///  * `stretch`
///
///    将背景图片拉伸到终端的完整尺寸，不保持宽高比。
///
///  * `none`
///
///    不缩放背景图片。
///
/// 默认值为 `contain`。
///
/// 自 1.2.0 起可用。
@"background-image-fit": BackgroundImageFit = .contain,

/// 是否重复平铺背景图片。
///
/// 设为 true 时，若背景图片未能完全填满终端区域、周围会留下空白，则该图片会被重复
/// 平铺。
///
/// 默认值为 `false`。
///
/// 自 1.2.0 起可用。
@"background-image-repeat": bool = false,

/// 选中文本的前景色与背景色。若未设置，选中区域的颜色即为窗口背景色与前景色的反色
/// （注意：不要与单元格的前景色/背景色混淆）。
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
/// 自 1.2.0 版本起，还可设为 `cell-foreground` 以匹配单元格前景色，或设为
/// `cell-background` 以匹配单元格背景色。
@"selection-foreground": ?TerminalColor = null,
@"selection-background": ?TerminalColor = null,

/// 输入时是否清除选中文本。默认值为 `true`。这是多数终端模拟器以及文本输入框的
/// 惯常行为。若设为 `false`，输入时不会清除选中文本。
///
/// “输入”在此特指任何产生数据并发送给终端内运行程序（例如 shell）的非修饰键
/// （shift、control、alt 等）按键。此外，当进入任何预编辑或组字状态时（例如输入
/// 日语等语言），选中区域也会被清除。
///
/// 若设为 `false`，仍可通过单击一次或按 `escape` 手动清除选中区域。
///
/// 自 1.2.0 起可用。
@"selection-clear-on-typing": bool = true,

/// 复制后是否清除选中文本。默认值为 `false`。
///
/// 设为 `true` 时，任何由 `copy_to_clipboard` 快捷键触发的复制操作完成后都会自动
/// 清除选中区域。需要注意的是，若复制是由 `copy-on-select` 触发的，则不会清除。
///
/// 设为 `false` 时，复制后选中区域仍然可见，便于确认复制了什么内容，也便于对同一
/// 选区继续执行其他操作。
@"selection-clear-on-copy": bool = false,

/// 在双击等文本选择操作中作为单词边界的字符。选择单词时，选区会在遇到其中任一字符
/// 处停止。
///
/// 这与 zsh 的 `WORDCHARS` 环境变量类似，区别在于此处指定的是边界字符而非单词字符。
/// 默认值包含代码与散文中通常用于分隔单词的常见分隔符和标点。
///
/// 该字符串中的每个字符都会成为一个单词边界。支持多字节 UTF-8 字符，但只能指定单个
/// 码位，不支持多码位序列（例如 emoji）。
///
/// 空字符（U+0000）始终被视为边界，无需包含在该配置中。
///
/// 默认值：``\t '"│`|:;,()[]{}<>$``
///
/// 要增删特定字符，可将该项设为自定义值。例如若希望把分号视为单词的一部分：
///
///     selection-word-chars = "\t '\"│`|:,()[]{}<>$"
///
/// 自 1.3.0 起可用。
@"selection-word-chars": SelectionWordChars = .{},

/// 前景色与背景色之间的最小对比度。对比度取值介于 1 与 21 之间，取值为 1 表示允许
/// 完全没有对比（例如黑底黑字）。该值即 [WCAG 2.0 规范](https://www.w3.org/TR/WCAG20/)
/// 所定义的对比度。
///
/// 若只想避免出现不可见文本（与背景同色），取 1.1 较为合适；若想避免出现难以辨读的
/// 文本，取 3 或更高较为合适。取值越高，文本越可能变为纯黑或纯白。
///
/// 该取值不适用于 Emoji 和图片。
@"minimum-contrast": f64 = 1,

/// 许多终端程序所使用的 256 色调色板。该配置的语法为 `N=COLOR`，其中 `N` 取 0 到
/// 255（对应终端颜色表中的 256 种颜色），`COLOR` 为常见的 RGB 颜色码（例如
/// `#AABBCC` 或 `AABBCC`）或 X11 具名颜色。例如 `palette = 5=#BB78D9` 会设置
/// “紫色”。
///
/// 调色板索引可用十进制、二进制、八进制或十六进制表示。默认按十进制解析，除非使用
/// 前缀：`0b` 表示二进制，`0o` 表示八进制，`0x` 表示十六进制。
///
/// 关于各颜色索引的定义及其惯常对应关系，
/// [参见这份速查表](https://www.ditig.com/256-colors-cheat-sheet)。
///
/// 对多数主题而言，只需设置前 16 种颜色（0–15），调色板的其余部分（16–255）默认会
/// 自动生成（详见 `palette-generate`）。
palette: Palette = .{},

/// 是否根据基础的 16 种 ANSI 颜色自动生成扩展的 256 色调色板（索引 16–255）。
///
/// 这样主题作者只需指定基础的 16 种颜色，其余部分便会以一致且美观的方式自动生成。
///
/// 启用后，6×6×6 色立方与 24 级灰度渐变会由基础调色板插值得到，整体观感更协调。
/// 已通过 `palette` 显式设置的颜色永远不会被覆盖。
///
/// 默认值为 false（禁用），因为许多使用 256 色调色板的旧程序会硬编码地假定这些颜色
/// 的具体取值（多数假定为 xterm 的 256 色调色板）。不过对于希望自定义调色板又不想
/// 逐一指定全部 256 种颜色的主题作者和用户来说，该功能仍然非常有用。
///
/// 关于生成方式的更多信息，参见：
/// https://gist.github.com/jake-stewart/0a8ea46159a7da2c808e5be2177e1783
///
/// 自 1.3.0 起可用。
@"palette-generate": bool = false,

/// 在启用 `palette-generate` 时反转所生成的调色板颜色，使颜色按相反顺序排列。这样
/// 基于调色板的程序在浅色和深色模式下都能有良好表现，因为调色板始终是相对合适的
/// 颜色。
///
/// 默认关闭，因为部分旧式终端程序硬编码地假定调色板索引 16–231 是由暗到亮排列的，
/// 启用该项会使它们变得难以辨读。这并非一个普遍成立的假设，我们鼓励现代终端程序以
/// 更具语义的方式使用这些索引。
///
/// 若 `palette-generate` 已禁用，则该配置无效。
///
/// 更多信息参见 `palette-generate`。
///
/// 自 1.3.0 起可用。
@"palette-harmonious": bool = false,

/// 光标的颜色。若未设置，会选用默认值。
///
/// 直接指定颜色时可用十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
///
/// 此外还可使用一些特殊值，使颜色在运行时与其他颜色保持一致：
///
///   * `cell-foreground` - 与单元格前景色一致。
///     （自 1.2.0 起可用）
///
///   * `cell-background` - 与单元格背景色一致。
///     （自 1.2.0 起可用）
@"cursor-color": ?TerminalColor = null,

/// 光标的不透明度（透明度的反面）。取值为 1 表示完全不透明，取值为 0 表示完全透明。
/// 小于 0 或大于 1 的取值会被钳制到最接近的有效值。注意，0.3 这类足够小的取值可能
/// 使光标实际不可见，导致难以找到光标。
@"cursor-opacity": f64 = 1.0,

/// 光标的样式。该配置设定的是默认样式，运行中的程序仍可通过转义序列（例如 `CSI q`）
/// 显式请求某种光标样式，shell 配置也常会请求特定的光标样式。
///
/// 注意，无论该配置为何，shell 集成都会在提示符处自动把光标设为竖线。要禁用该行为，
/// 可指定 `shell-integration-features = no-cursor`，或完全禁用 shell 集成。
///
/// 有效值为：
///
///   * `block`
///   * `bar`
///   * `underline`
///   * `block_hollow`
@"cursor-style": terminal.CursorStyle = .block,

/// 设置光标默认的闪烁状态。这只是默认状态，运行中的程序可通过 `DECSCUSR`（`CSI q`）
/// 覆盖光标样式。
///
/// 若未设置该项，光标默认闪烁。注意，如下文所述，这与取值为 “true” 并不相同。
///
/// 若该项完全未设置（`null`），Ghostty 会遵循 DEC 模式 12（AT&T 光标闪烁）作为
/// 开关闪烁的另一种方式。若该项被设为 null 以外的任何取值，DEC 模式 12 会被忽略，
/// 但 `DECSCUSR` 仍然有效。
///
/// 有效值为：
///
///   * ` `（留空）
///   * `true`
///   * `false`
@"cursor-style-blink": ?bool = null,

/// 光标下方文本的颜色。若未设置，会选用默认值。
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
/// 自 1.2.0 版本起，还可设为 `cell-foreground` 以匹配单元格前景色，或设为
/// `cell-background` 以匹配单元格背景色。
@"cursor-text": ?TerminalColor = null,

/// 允许通过点按提示符文本中的某个位置来移动光标。
///
/// 该功能依赖 `OSC 133` 提示符标记。Fish（v4.1+）和 Nu（0.111+）等 shell 原生支持
/// 该标记，其他 shell 可能需要额外配置或启用 Ghostty 的 shell 集成功能。
///
/// 依 shell 而定，该功能或是把点按位置转换为一串合成的方向键移动，或是直接向 shell
/// 发送点按事件。两种方式在边界情形下都可能出现意料之外的行为。
@"cursor-click-to-move": bool = true,

/// 输入时立即隐藏鼠标指针。当鼠标被使用（按键、移动等）时，指针会重新显示。特定平台
/// 的行为可能规定了其他重新显示指针的场景，例如在 macOS 上，新建窗口、标签页或分屏
/// 时指针会重新显示。
@"mouse-hide-while-typing": bool = false,

/// 何时将界面滚动到底部。格式为以逗号分隔的待启用选项列表。在选项前加 `no-` 前缀
/// 表示禁用该选项，省略的选项采用其默认值。
///
/// 可用选项：
///
/// - `keystroke` 启用后，当用户按下会向 PTY 发送数据的按键时（基本上是除修饰键和
///   由 Ghostty 处理的快捷键之外的所有按键），将界面滚动到底部。
///
/// - `output` 启用后，当有新数据需要显示时（例如终端打印了新行），将界面滚动到底部。
///
/// 默认值为 `keystroke, no-output`。
@"scroll-to-bottom": ScrollToBottom = .default,

/// 决定运行中的程序能否检测到鼠标点击时按下的 shift 键。通常 shift 键用于扩展鼠标
/// 选区。
///
/// 默认值 `false` 表示 shift 键不随鼠标协议发送，而是用于扩展选区。运行中的程序可
/// 通过 `XTSHIFTESCAPE` 序列有条件地覆盖该取值。
///
/// 取值 `true` 表示 shift 键随鼠标协议发送，但运行中的程序可通过 `XTSHIFTESCAPE`
/// 覆盖该行为。
///
/// 取值 `never` 与 `false` 相同，但运行中的程序无法通过 `XTSHIFTESCAPE` 覆盖该行为。
/// 取值 `always` 与 `true` 相同，但运行中的程序同样无法通过 `XTSHIFTESCAPE` 覆盖。
///
/// 若希望即使程序另有请求也始终让 shift 扩展鼠标选区，请设为 `never`。
///
/// 有效值为：
///
///   * `true`
///   * `false`
///   * `always`
///   * `never`
@"mouse-shift-capture": MouseShiftCapture = .false,

/// 启用或禁用鼠标上报。设为 `false` 时，即使终端程序请求鼠标上报，鼠标事件也不会
/// 上报给它们。这样便可始终用鼠标进行选择和其他终端界面交互，而不会被程序捕获鼠标
/// 输入。
///
/// 设为 `true`（默认值）时，终端程序可以请求鼠标上报，并按其请求的模式接收鼠标事件。
///
/// 该项可通过 `toggle_mouse_reporting` 快捷键动作在运行时切换。
@"mouse-reporting": bool = true,

/// 鼠标滚轮滚动距离的倍数。
///
/// 可使用 `precision:` 或 `discrete:` 前缀，只为特定类型的设备设置倍数。两者可用
/// 逗号分隔以同时设置，例如 `precision:0.1,discrete:3`。若不使用前缀，该倍数适用于
/// 所有滚动设备。前缀写法自 Ghostty 1.2.1 起引入。
///
/// 取值会被钳制到 [0.01, 10,000]。这两端都属于极端取值，设为任一极端都很可能带来
/// 糟糕的体验。
///
/// 离散设备的默认值为 "3"，精密设备的默认值为 "1"。
@"mouse-scroll-multiplier": MouseScrollMultiplier = .default,

/// 背景的不透明度（透明度的反面）。取值为 1 表示完全不透明，取值为 0 表示完全透明。
/// 小于 0 或大于 1 的取值会被钳制到最接近的有效值。
///
/// 在 macOS 上，终端进入原生全屏时背景不透明度会被禁用。这是因为此时背景会变为灰色，
/// 可能导致其他控件透出，通常并不理想。
///
/// 在 macOS 上，更改该配置需要完全重启 Ghostty。
@"background-opacity": f64 = 1.0,

/// 对显式设置了背景色的单元格也应用背景不透明度。
///
/// 通常 `background-opacity` 只作用于窗口背景。若某个单元格显式设置了背景色（例如
/// 红色），该背景色会完全不透明。由此带来的一个后果是：Neovim、Tmux 等会重绘终端
/// 背景色的程序可能不遵循 `background-opacity`（这是设计使然）。
///
/// 设为 `true` 后，无论单元格是否显式设置了背景色，`background-opacity` 都会应用于
/// 所有单元格。
///
/// 自 1.2.0 起可用。
@"background-opacity-cells": bool = false,

/// 当 `background-opacity` 小于 1 时是否对背景进行模糊。
///
/// 有效值为：
///
///   * 表示 *模糊强度* 的非负整数
///   * `false`，等价于模糊强度 0
///   * `true`，等价于默认模糊强度 20，这一强度可获得较好的模糊效果。更高的模糊强度
///     可能引起异常渲染和性能问题。
///
/// 在 macOS 26.0 及更高版本上，还可设置一些特殊值以使用 macOS 原生玻璃效果：
///
///   * `macos-glass-regular` - 带一定不透明度的标准玻璃效果
///   * `macos-glass-clear` - 高度透明的玻璃效果
///
/// 若设置了上述 macOS 取值，则在非 macOS 平台上等同于 `background-blur = true`。
///
/// 在 Linux 上具体的模糊强度会被忽略，任何正整数或 `true` 都会启用背景模糊。在
/// Wayland 上，Ghostty 使用
/// [`ext-background-effect-v1`](https://wayland.app/protocols/ext-background-effect-v1)
/// 协议来启用模糊效果，但并非所有合成器都支持该协议。请查阅所用合成器或桌面环境的
/// 文档，了解其模糊支持情况及配置方式。
///
/// 在 X11 上，只有在使用 KDE Plasma 的 KWin 合成器时才能启用模糊。
@"background-blur": BackgroundBlur = .false,

/// 未聚焦分屏的不透明度（透明度的反面）。未聚焦的分屏默认会略微变淡，以便看清哪个
/// 分屏处于聚焦状态。要禁用该特性，请将该值设为 1。
///
/// 取值为 1 表示完全不透明，取值为 0 表示完全透明。由于 “0” 并无实用价值（会让窗口
/// 看起来非常怪异），最小值为 0.15。该取值看起来仍然怪异，但至少还能看清内容。超出
/// 0.15 到 1 范围的取值会被钳制到最接近的有效值。
@"unfocused-split-opacity": f64 = 0.7,

/// 用于使未聚焦分屏变暗的颜色。变暗是通过在分屏之上渲染一个半透明矩形实现的。该配置
/// 设定该矩形的颜色，可用于精细控制变暗效果。
///
/// 默认取背景色。
///
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
@"unfocused-split-fill": ?Color = null,

/// 分屏分隔线的颜色。若未设置，会选用默认值。
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
///
/// 自 1.1.0 起可用。
@"split-divider-color": ?Color = null,

/// 控制 Ghostty 何时保留已放大的分屏。通常情况下，任何改变窗口内分屏树焦点或布局的
/// 操作都会取消分屏放大。该配置用于调整这一行为。
///
/// 设为 `navigation` 可在切换到其他分屏时（例如通过 `goto_split`）保留分屏放大状态，
/// 此时放大的分屏会变为新聚焦的分屏，而不是取消放大。
///
/// 任何选项都可加 `no-` 前缀以禁用该选项。
///
/// 示例：`split-preserve-zoom = navigation`
///
/// 自 1.3.0 起可用。
@"split-preserve-zoom": SplitPreserveZoom = .{},

/// 搜索匹配项的前景色与背景色。该配置仅适用于未聚焦的匹配项，也称候选匹配项。
///
/// 有效值：
///
///   - 十六进制（`#RRGGBB` 或 `RRGGBB`）
///   - X11 具名颜色
///   - "cell-foreground" 表示与单元格前景色一致
///   - "cell-background" 表示与单元格背景色一致
///
/// 默认值为金黄色背景上的黑色文本。
@"search-foreground": TerminalColor = .{ .color = .{ .r = 0, .g = 0, .b = 0 } },
@"search-background": TerminalColor = .{ .color = .{ .r = 0xFF, .g = 0xE0, .b = 0x82 } },

/// 当前选中的搜索匹配项的前景色与背景色。该匹配项即使用上一个/下一个搜索导航时会
/// 跳转到的聚焦匹配项。
///
/// 有效值：
///
///   - 十六进制（`#RRGGBB` 或 `RRGGBB`）
///   - X11 具名颜色
///   - "cell-foreground" 表示与单元格前景色一致
///   - "cell-background" 表示与单元格背景色一致
///
/// 默认值为浅桃色背景上的黑色文本。
@"search-selected-foreground": TerminalColor = .{ .color = .{ .r = 0, .g = 0, .b = 0 } },
@"search-selected-background": TerminalColor = .{ .color = .{ .r = 0xF2, .g = 0xA5, .b = 0x7E } },

/// 要运行的命令，通常是一个 shell。若该值不是绝对路径，会在 `PATH` 中查找。若未
/// 设置，会从系统中查找一个默认值。默认值的查找规则为：
///
///   * `SHELL` 环境变量
///
///   * `passwd` 条目（用户信息）
///
/// 该值可以包含运行命令时附带的额外参数。若提供了额外参数，命令会通过 `/bin/sh -c`
/// 执行，以便由 shell 完成参数展开。
///
/// 若要完全避免 shell 展开，可为命令加上 `direct:` 前缀，例如 `direct:nvim foo`。
/// 这样可以省去绕行 `/bin/sh`，但也不再支持任何 shell 解析，例如含空格的参数、带
/// `~` 的文件路径、通配符等。（自 1.2.0 起可用）
///
/// 也可以显式为命令加上 `shell:` 前缀，强制始终用 shell 包裹该命令。当 Ghostty
/// 自动选择模式的启发式判断出错时，可用它来确保行为符合预期。（自 1.2.0 起可用）
///
/// 该命令会用于所有新建的终端界面，即新窗口、新标签页等。若只想在 Ghostty 启动时
/// 创建的第一个终端界面中运行某个命令，请使用 `initial-command` 配置。
///
/// Ghostty 支持常见的 `-e` 标志，用于执行带参数的命令，例如
/// `ghostty -e fish --with --custom --args`。该标志会设置 `initial-command`
/// 配置，详见该配置的说明。
command: ?Command = null,

/// 与 “command” 相同，但只作用于 Ghostty 启动时创建的第一个终端界面。后续创建的
/// 终端界面会使用 `command` 配置。
///
/// 第一个终端界面创建（或关闭）之后，没有办法再自动运行该初始命令。因此在运行时
/// 设置该项虽然有效，但只有在下一个终端界面恰好是有史以来第一个被创建时才会生效。
///
/// 若使用 `ghostty` 命令行工具，还有一个直接带参数设置该项的快捷方式：使用 `-e`
/// 标志，例如 `ghostty -e fish --with --custom --args`。`-e` 标志还会自动强制
/// 另外几项行为：
///
///   * 禁用 shell 展开，因为输入内容预期已由上游完成 shell 展开（例如由用于输入
///     `ghostty -e` 命令的那个 shell 完成）。
///
///   * `gtk-single-instance=false` - 确保启动一个新实例并使命令行参数生效。
///
///   * `quit-after-last-window-closed=true` - 确保命令退出时 Ghostty 进程随之退出。
///     此外 `quit-after-last-window-closed-delay` 会被取消设置。
///
///   * `shell-integration=detect`（若原值不是 `none`）- 避免把配置的 shell 集成
///     强行注入命令的环境。使用 `-e` 时执行的很可能并非 shell，强制 shell 集成
///     很可能引发问题（例如把命令包进 shell、设置环境变量等）。这是一项防止意外
///     行为的安全措施。若希望对 `-e` 执行的命令启用 shell 集成，必须适当命名可执行
///     文件，或手动 source shell 集成脚本。
@"initial-command": ?Command = null,

/// 控制何时发送命令完成通知。共有三个选项：
///
/// * `never` - 从不发送通知（默认值）。
/// * `unfocused` - 仅当命令所在界面未聚焦时发送通知。
/// * `always` - 始终发送通知。
///
/// 命令完成通知要求启用 shell 集成，或由 shell 发送 OSC 133 转义序列来标记命令的
/// 开始与结束。
///
/// 在 GTK 上，快捷菜单中有一项可为单条命令启用命令完成通知，其优先级高于 `never`
/// 和 `unfocused` 选项。
///
/// 自 1.3.0 起可用。
@"notify-on-command-finish": NotifyOnCommandFinish = .never,

/// 若已启用命令完成通知，该配置控制以何种方式通知用户。
///
/// 可用选项：
///
/// * `bell` - 默认启用
/// * `notify` - 默认禁用
///
/// 多个选项可用逗号分隔的列表组合。在选项前加 `no-` 前缀表示取反，例如
/// `no-bell,notify`。
///
/// 自 1.3.0 起可用。
@"notify-on-command-finish-action": NotifyOnCommandFinishAction = .{
    .bell = true,
    .notify = false,
},

/// 若已启用命令完成通知，该配置控制命令需运行多久才会发送通知。默认值为五秒。
///
/// 时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
/// 相加得到总时长。
///
/// 允许的时间单位如下：
///
///   * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
///   * `d` - 一个 SI 日，即 86400 秒。
///   * `h` - 一小时，即 3600 秒。
///   * `m` - 一分钟，即 60 秒。
///   * `s` - 一秒。
///   * `ms` - 一毫秒，即 0.001 秒。
///   * `us` 或 `µs` - 一微秒，即 0.000001 秒。
///   * `ns` - 一纳秒，即 0.000000001 秒。
///
/// 示例：
///   * `1h30m`
///   * `45s`
///
/// 单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
/// 避免，后续更新可能不再允许。
///
/// 最大值为 `584y 49w 23h 34m 33s 709ms 551µs 615ns`，超过该值会被钳制到最大值。
///
/// 自 1.3.0 起可用
@"notify-on-command-finish-after": Duration = .{ .duration = 5 * std.time.ns_per_s },

/// 传递给终端界面中所启动命令的额外环境变量。格式为 `env=KEY=VALUE`。
///
/// `env = foo=bar`
/// `env = bar=baz`
///
/// 将 `env` 设为空字符串会把整个映射重置为默认值（空）。
///
/// `env =`
///
/// 将某个键设为空字符串会把该键及其对应值从映射中移除。
///
/// `env = foo=bar`
/// `env = foo=`
///
/// 结果是 `foo` 不会被传递给所启动的命令。
///
/// 对同一个键多次赋值会覆盖此前的条目。
///
/// `env = foo=bar`
/// `env = foo=baz`
///
/// 结果是传递给所启动命令的是 `foo=baz`。
///
/// 这些环境变量会覆盖 Ghostty 已设置的同名环境变量。例如若设置了
/// `GHOSTTY_RESOURCES_DIR`，则此处设置的值会覆盖 Ghostty 通常自动注入的值。
///
/// 这些环境变量 _不会_ 传递给 Ghostty 为其他目的运行的命令，例如用于在浏览器中打开
/// URL 的 `open` 或 `xdg-open`。
///
/// 自 1.2.0 起可用。
env: RepeatableStringMap = .{},

/// 启动时作为输入发送给命令的数据。
///
/// Ghostty 会按常规规则启动所配置的 `command`，随后在任何其他输入之前，把此处指定
/// 的数据写入 pty。
///
/// 这些字节会原样发送，不作额外编码。因此对可能包含控制字符的输入需保持谨慎，它们
/// 可被用来在 shell 中执行程序。
///
/// 该值的格式为：
///
///   * `raw:<string>` - 原样发送文本。此处使用 Zig 字符串字面量语法，因此可以指定
///     控制字符和其他标准转义。
///
///   * `path:<path>` - 读取一个文件路径并发送其内容。该路径必须指向长度有限的文件，
///     例如不要使用 `/dev/stdin` 或 `/dev/urandom` 之类的设备，它们会让终端启动
///     无限期阻塞。文件大小上限为 10MB，以防内存占用过高。若文件超过该大小，应自行
///     编写脚本读取文件并发送给终端。
///
/// 若未找到有效前缀，则视为 `raw:` 输入。这是出于易用性的取舍，让常见情形下可以直接
/// 写 `input = "Hello, world!"`，而无需为每个值都加 `raw:` 前缀。
///
/// 该配置可重复多次以发送更多数据。各段数据会直接拼接，中间不插入任何分隔字符
/// （例如不会插入换行）。
///
/// 若任一输入来源不存在，则所有输入都不会被发送。输入来源要到终端启动时才会校验，
/// 因此缺失的路径不会在配置校验阶段暴露出来。
///
/// 在运行时更改该配置只会影响新建的终端。
///
/// 自 1.2.0 起可用。
input: RepeatableReadableIO = .{},

/// 若为 true，命令退出后仍保持终端打开。通常运行中的命令（例如 shell）退出时，终端
/// 窗口会随之关闭。该项为 true 时，终端窗口会一直保持打开，直到接收到任意按键。
///
/// 该配置主要用于脚本或调试。
@"wait-after-command": bool = false,

/// 运行时长低于该毫秒数时，进程退出被视为异常退出。该配置用于在进程退出过快时显示
/// 错误提示。
///
/// 在 Linux 上，这还须配合非零退出码。在 macOS 上则允许任意退出码，因为 shell 进程
/// 是通过 login 命令启动的。
@"abnormal-command-exit-runtime": u32 = 250,

/// 回滚缓冲区的大小，以字节为单位，其中也包含活动屏幕。无论该项设为何值，可见屏幕
/// 所需的内存总会被分配，余下部分才是回滚缓冲区的上限。
///
/// 达到该上限后，最旧的行会从回滚缓冲区中移除。
///
/// 回滚内容存放在内存中，并在该上限内按需惰性分配，因此设置很大的上限并不会立即占用
/// 相应大小的内存。在启用了回滚压缩的受支持系统上，Ghostty 会在终端空闲时尝试压缩
/// 当前不可见的纯历史页面。视回滚内容而定，这可以降低物理内存占用。
///
/// 该上限衡量的始终是终端页面未压缩的逻辑大小。压缩并不能让 Ghostty 保留超过所配置
/// 上限的历史内容。访问已压缩的历史内容时会透明地还原，可能使终端的物理内存占用重新
/// 上升。
///
/// 该大小按终端界面计算，而非整个应用。
///
/// 另有 `scrollback-limit-lines` 可设置行数上限；若两个上限都已设置，则以先达到的
/// 那个决定何时移除回滚内容。
///
/// 默认值为 50 MB。设为 `unlimited` 可取消字节上限。
///
/// 该项可在运行时更改，但只影响新建的终端界面。
@"scrollback-limit-bytes": Limit(usize, 50_000_000) = .default,

/// 回滚内容保留的最大行数，不含活动屏幕。软换行的行按多行计算。
///
/// 该上限是一个估计值。在内部实现上，Ghostty 只会按最小分配单元（称为“页”）为单位
/// 裁剪行。一页的大小取决于屏幕上占用了多少样式、字素等，实际可能从几行到数百行不等。
/// 重要的是无论如何内存都有上限。这意味着实际限制的行数在实践中很可能略高于配置值。
///
/// 默认值为 `unlimited`。另有 `scrollback-limit-bytes` 可设置字节上限；若两个上限
/// 都已设置，则以先达到的那个决定何时移除回滚内容。
///
/// 该项可在运行时更改，但只影响新建的终端界面。
@"scrollback-limit-lines": Limit(usize, std.math.maxInt(usize)) = .default,

/// 终端空闲时是否压缩回滚页面。
///
/// Ghostty 会尽力做到仅在空闲时压缩、按需解压，因此压缩不会降低 IO 吞吐量。建议保持
/// 开启。
///
/// 无论该设置为何，回滚上限始终是未压缩的逻辑上限，因此禁用压缩会增加物理内存占用，
/// 但不改变保留的历史内容数量。
///
/// 以文本为主的终端历史通常可压缩到未压缩页面内存的约 10% 到 30%，即被压缩页面的
/// 物理内存减少 70% 到 90%。压缩带来的节省取决于具体内容。
///
/// 注意 Ghostty 的做法是：压缩后释放物理/常驻内存，但保留虚拟映射。因此虚拟内存
/// 占用不会下降，物理内存占用会下降。
///
/// 在运行时更改该项只影响后续的压缩工作。已被压缩的页面会保持压缩状态，直到其内容
/// 被访问。
@"scrollback-compression": bool = true,

/// 控制何时显示用于滚动回滚缓冲区的滚动条。
///
/// 默认值为 `system`。
///
/// 有效值：
///
///   * `system` - 遵循系统设置决定何时显示滚动条。在 macOS 上，仅在正在滚动或指针
///     悬停于滚动槽时显示滚动条。若系统设置为“始终”，则指针位于滚动槽区域时会显示
///     滚动条。
///
///   * `never` - 从不显示滚动条。仍可通过鼠标、快捷键动作等方式滚动，只是不会出现
///     表示滚动条的可视控件。
scrollbar: Scrollbar = .system,

/// 用正则表达式匹配终端文本，并把点按该文本关联到某个动作。可用于匹配 URL、文件路径
/// 等。动作可以是用系统打开程序打开（例如 `open` 或 `xdg-open`），也可以是执行任意
/// 绑定动作。
///
/// 配置在前的链接优先级高于配置在后的链接。
///
/// 始终存在一条默认链接，用于匹配 URL 并交由系统打开程序打开。该默认链接可通过
/// `link-url` 禁用。
///
/// TODO：该项目前还无法设置！
link: RepeatableLink = .{},

/// 启用 URL 匹配。按住 control（Linux）或 command（macOS）并悬停时匹配 URL，并用
/// 该链接对应的系统默认程序打开。
///
/// 在所有已配置的链接（参见 `link`）中，URL 匹配器的优先级始终最低。若要自定义 URL
/// 匹配，请使用 `link` 并禁用该项。
@"link-url": bool = true,

/// 启用由 OSC 8 转义序列创建的超链接。禁用后，OSC 8 超链接不会被高亮、预览、复制或
/// 打开。
///
/// 该项不影响由 `link-url` 控制的 URL 匹配。
///
/// 自 1.4.0 起可用。
@"link-osc8": bool = true,

/// 为匹配到的 URL 显示链接预览。
///
/// 设为 true 时，所有匹配到的 URL 都会显示链接预览；设为 false 时从不显示；设为
/// "osc8" 时仅为由 OSC 8 序列创建的超链接显示预览（此时链接文本可能与链接目标不同）。
///
/// 自 1.2.0 起可用。
@"link-previews": LinkPreviews = .true,

/// 窗口是否以最大化状态启动。该设置作用于新建窗口，不作用于标签页、分屏等。不过它会
/// 作用于所有新建窗口，而不只是第一个。
///
/// 自 1.1.0 起可用。
maximize: bool = false,

/// 新建窗口时以全屏启动。该设置作用于新建窗口，不作用于标签页、分屏等。不过它会作用
/// 于所有新建窗口，而不只是第一个。
///
/// 允许的取值为：
///
///   * `false` - 不以全屏启动（默认值）
///   * `true` - 以原生全屏启动
///   * `non-native` -（仅 macOS）以非原生全屏启动并隐藏菜单栏。由于不使用动画，
///     该方式比原生全屏更快。在非 macOS 平台上其行为与 `true` 相同。
///   * `non-native-visible-menu` -（仅 macOS）以非原生全屏启动并保持菜单栏可见。
///     在非 macOS 平台上其行为与 `true` 相同。
///   * `non-native-padded-notch` -（仅 macOS）以非原生全屏启动并隐藏菜单栏，同时为
///     带刘海的设备预留内边距。在非 macOS 平台上其行为与 `true` 相同。
///
/// 重要提示：标签页在非原生全屏模式下无法使用。非原生全屏会移除标题栏，而 macOS
/// 原生标签页需要标题栏。若要使用标签页，请改用 `true`（原生全屏）。
///
/// 在 macOS 上，若 `window-decoration` 设为 `false`，则 `true`（原生全屏）无效，
/// 因为 macOS 的原生全屏需要窗口装饰。
fullscreen: Fullscreen = .false,

/// Ghostty 用于窗口的标题。设置后，窗口标题会始终固定为该标题，Ghostty 会忽略程序
/// （例如 Neovim）可能发送的任何设置标题的转义序列。
///
/// 若想要空白标题，可用引号把值设为一个或多个空格，例如 `title = " "`，这实际上会
/// 隐藏标题。之所以必须这样做，是因为设置空值会把标题重置为运行中程序的默认值。
///
/// 该配置可在运行时重新加载。若已设置，所有窗口的标题都会更新；若取消设置，下一次
/// 标题变更转义序列会被采纳，但此前的变更不会追溯生效。后一种情况下，可能需要重启
/// Neovim 之类的程序才能得到新标题。
title: ?[:0]const u8 = null,

/// 用于更改应用程序类名（application class）的设置。
///
/// 该配置控制 X11 下 `WM_CLASS` 属性的 class 字段（在 X11 环境中运行时）、Wayland
/// 下的 application ID（在 Wayland 环境中运行时），以及 Ghostty 连接 DBus 所用的
/// 总线名称。
///
/// 注意，在 `gtk-single-instance=true` 下启动时，各次启动之间更改该值会创建彼此
/// 独立的 Ghostty 新实例。详见该选项的说明。
///
/// 更改该值可能导致无法通过 `.desktop` 文件、DBus 激活或 systemd 用户服务启动
/// Ghostty，因为系统预期 Ghostty 在启动时使用默认的 `class` 连接 DBus。
///
/// 类名必须符合 [GTK 文档](https://docs.gtk.org/gio/type_func.Application.id_is_valid.html)
/// 中规定的要求。
///
/// 默认值为 `com.mitchellh.ghostty`。
///
/// 该配置仅影响 GTK 构建。
class: ?[:0]const u8 = null,

/// 该配置控制在 X11 环境中运行时 `WM_CLASS` 属性的 instance name 字段，在其他环境
/// 下无效。
///
/// 默认值为 `ghostty`。
///
/// 该配置仅影响 GTK 构建。
@"x11-instance-name": ?[:0]const u8 = null,

/// 启动命令后要切换到的目录。
///
/// 该设置的优先级低于 `window-inherit-working-directory`。若同一进程中已存在先前的
/// Ghostty 终端，则以 `window-inherit-working-directory` 为准；否则使用该设置。
/// 通常该设置只对第一个窗口起作用。
///
/// 除下列特殊场景外，默认值为 `inherit`。在 macOS 上，若 Ghostty 能检测到自己是由
/// launchd（双击）或 `open` 启动的，则默认值为 `home`。在使用 GTK 的 Linux 上，
/// 若 Ghostty 能检测到自己是由桌面启动器启动的，则默认值为 `home`。
///
/// 该值必须是绝对路径、以 `~/` 开头的路径（波浪号会展开为用户主目录），或下列特殊
/// 值之一：
///
///   * `home` - 执行用户的主目录。
///
///   * `inherit` - 启动进程的工作目录。
@"working-directory": ?WorkingDirectory = null,

/// 快捷键绑定。格式为 `trigger=action`。重复的触发条件会覆盖此前设置的值。动作列表
/// 可在文档中查阅，或使用 `ghostty +list-actions` 命令获取。
///
/// 触发条件（Trigger）：以 `+` 分隔的按键与修饰键列表。例如：`ctrl+a`、
/// `ctrl+shift+b`、`up`。
///
/// 若按键是单个 Unicode 码位，则该触发条件会匹配任何产生该码位的按键动作。这会受
/// 键盘布局影响。例如 `a` 在 QWERTY 键盘上匹配 `a` 键，而在 AZERTY 键盘上匹配 `q`
/// 键（假定物理布局为美式）。
///
/// 对于 Unicode 码位，匹配方式是比较修饰键集合与未加修饰的码位。未加修饰的码位在
/// 其他软件中有时称为“未按 shift 的字符”，但这里考虑的是全部修饰键，而不只是 shift。
/// 例如 `ctrl+a` 匹配 `a`，但不匹配 `ctrl+shift+a`（在美式键盘上即 `A`）。
///
/// 此外，码位匹配不区分大小写，未加修饰的码位在比较前总会做大小写折叠。因此配置的
/// `ctrl+A` 会在按下 `ctrl+a` 时匹配。注意这意味着某些组合键在特定键盘布局下无法
/// 实现。例如在美式键盘上 `ctrl+_` 是不可能的，因为 `_` 是 `shift+-`，而
/// `ctrl+shift+-` 并不等于 `ctrl+_`（因为修饰键不匹配）。关于不可能的组合键，Qt
/// 开发者撰写的这份资料讲解得很好：
/// https://doc.qt.io/qt-6/qkeysequence.html#keyboard-layout-issues
///
/// 物理键码可使用 [W3C 规范](https://www.w3.org/TR/uievents-code/)中定义的任意键码
/// 指定。例如 `KeyA` 会匹配美式标准键盘上的物理 `a` 键，与键盘布局无关。这些键码
/// 区分大小写。
///
/// 出于美观考虑，W3C 键码也支持蛇形命名。例如 `key_a` 等价于 `KeyA`。唯一的例外是
/// 功能键，例如 `F1` 写作 `f1`（不带下划线）。这源于内部代码使用蛇形命名，但该写法
/// 是有意支持并经过测试的，可放心使用。它允许写出全小写的绑定，笔者认为这样更美观。
///
/// `insert`、`up`、`f5` 等功能键同样使用前述 W3C 规范中定义的键名指定。
///
/// 物理键的匹配优先级始终高于 Unicode 码位，因此若同时指定了 `a` 和 `KeyA`，无论
/// 配置顺序如何，都会使用物理键。
///
/// 特殊键 `catch_all` 可用于匹配任何未被其他绑定占用的按键。它可与修饰键组合，例如
/// `ctrl+catch_all` 会匹配任何与 `ctrl` 同时按下且未被其他绑定占用的按键。查找绑定
/// 时，Ghostty 先尝试匹配带修饰键的 `catch_all`；若未匹配到且事件带有修饰键，则回退
/// 到不带修饰键的 `catch_all`。
///
/// 有效的修饰键为 `shift`、`ctrl`（别名：`control`）、`alt`（别名：`opt`、`option`）
/// 和 `super`（别名：`cmd`、`command`）。可以使用修饰键本名或别名。调试快捷键时，
/// 输出中始终使用非别名的修饰键名。
///
/// 注意：键盘上的 fn 键或“地球仪”键不支持作为修饰键。这是 Ghostty 所依赖的操作系统
/// 与图形工具包的限制。
///
/// 关于触发条件的一些补充说明：
///
///   * 修饰键不能重复，`ctrl+ctrl+a` 无效。
///
///   * 修饰键与按键可以任意顺序排列，`shift+a+ctrl` 虽然 *怪异* 但有效。
///
///   * 只允许一个按键输入，`ctrl+a+b` 无效。
///
/// 也可以用 `>` 分隔多个触发条件，要求按顺序触发才执行动作。例如
/// `ctrl+a>n=new_window` 只有在用户先按 `ctrl+a`、再单独按 `n` 时才触发
/// `new_window` 动作。在其他软件中，这有时称为引导键（leader key）、组合键
/// （key chord）、键位表（key table）等。序列的段数没有硬性上限。
///
/// 警告：若把序列写作 `ghostty` 的命令行参数，通常需要给该快捷键加引号，因为 `>`
/// 在多数 shell 中是特殊字符。示例：ghostty --keybind='ctrl+a>n=new_window'
///
/// 触发序列有一些特殊处理：
///
///   * Ghostty 会无限期等待序列中的下一个按键，无法指定超时。要强制输出前缀键，
///     唯一的办法是另外绑定一个专门输出该键的快捷键（例如
///     `ctrl+a>ctrl+a=text:foo`），或按下一个未绑定的键，此时两个键都会发送给程序。
///
///   * 若在序列过程中按下未绑定的键，且存在会 `ignore` 该输入的 `catch_all` 绑定，
///     则整个序列被丢弃，不产生任何效果。否则整个序列会被编码并发送给运行中的程序，
///     如同没有设置过任何快捷键。
///
///   * 若序列中的某个前缀此前已被绑定，则该序列会覆盖此前的绑定。例如 `ctrl+a` 绑定
///     到 `new_window`，而 `ctrl+a>n` 绑定到 `new_tab`，则按下 `ctrl+a` 不会有任何
///     效果。
///
///   * 承上，若此前已绑定的序列前缀被用于一个新的非序列绑定，则此前绑定的整个序列都
///     会被解绑。例如先绑定了 `ctrl+a>n` 和 `ctrl+a>t`，之后又直接绑定 `ctrl+a`，
///     则 `ctrl+a>n` 和 `ctrl+a>t` 都会失效。
///
///   * 带 `global:` 或 `all:` 前缀的触发条件不允许使用触发序列。这是我们未来可能
///     解除的限制。
///
/// 动作（Action）是触发条件满足时要执行的操作，格式为 `action` 或 `action:param`。
/// 后一种形式只在该动作需要参数时有效。
///
///   * `ignore` - 什么也不做，忽略该按键输入。可用于把某些输入变为无效。
///
///   * `unbind` - 移除该绑定。此前的动作会被移除，若按键可打印则会透传给子命令。
///     unbind 会移除任何匹配的触发条件，包括带 `physical:` 前缀的触发条件（无需
///     指定该前缀）。
///
///   * `csi:text` - 发送一个 CSI 序列。例如 `csi:A` 发送“光标上移”。
///
///   * `esc:text` - 发送一个转义序列。例如 `esc:d` 删除到右侧单词末尾。
///
///   * `text:text` - 发送一个字符串，使用 Zig 字符串字面量语法。例如 `text:\x15`
///     发送 Ctrl-U。
///
///   * 其余所有动作可在文档中查阅，或使用 `ghostty +list-actions` 命令获取。
///
/// 关于动作的一些说明：
///
///   * `:` 之后的参数按原样取用。双引号或其他机制会被包含在内且 **不会** 被解析。
///     若要发送包含空格的字符串值，请把整个触发条件/动作用双引号括起来。示例：
///     `--keybind="up=csi:A B"`
///
/// keybind 还可指定一些额外的特殊值：
///
///   * `keybind=clear` 会清除所有已设置的快捷键。警告：这会移除在此之前的 **全部**
///     快捷键，包括默认快捷键。
///
/// 快捷键的触发条件可加上一些特殊前缀以改变其行为，这些前缀为：
///
///  * `all:`
///
///    使该快捷键作用于所有终端界面。默认情况下快捷键只作用于聚焦的终端界面；加上该
///    前缀后，快捷键会发送给所有终端界面。该前缀只对界面相关的动作有意义，对本就
///    全局的动作（例如 `quit`）没有影响。
///
///    自 1.0.0 起可用。
///
///  * `global:`
///
///    使该快捷键全局生效。默认情况下快捷键只在 Ghostty 内部、且满足相应条件时才生效
///    （应用已聚焦，有时还要求终端已聚焦等）。若希望快捷键在整个系统范围内生效
///    （例如 Ghostty 未聚焦时也生效），请指定该前缀。该前缀隐含 `all:`。
///
///    注意：该前缀并非在所有环境下都有效，详见下文补充说明。
///
///    在 macOS 上自 1.0.0 起可用，在 GTK 上自 1.2.0 起可用。
///
///  * `unconsumed:`
///
///    不消费该输入。默认情况下快捷键会消费输入，即对应的编码（若有）不会发送给终端中
///    运行的程序。若希望把编码后的值发送给程序，请在整条快捷键前加上 `unconsumed:`
///    前缀，例如 `unconsumed:ctrl+a=reload_config`。无论该设置如何，带 `global:`
///    或 `all:` 前缀的快捷键始终消费输入，因为它们不与特定终端界面关联，永远不会被
///    编码。
///
///    自 1.0.0 起可用。
///
///  * `performable:`
///
///    仅在动作确实可执行时才消费输入。例如 `copy_to_clipboard` 动作只在存在可复制的
///    选区时才消费输入；若没有选区，Ghostty 的行为如同未设置该快捷键。该前缀对带
///    `global:` 或 `all:` 前缀的快捷键无效。对于按键序列，若动作不可执行则会重置该
///    序列（表现与完全未设置快捷键一致）。
///
///    可执行判定型（performable）的快捷键不会作为菜单快捷键出现在应用菜单中，因为
///    菜单快捷键会强制执行动作而不考虑终端状态。此类快捷键仍然有效，只是不会在菜单中
///    显示为快捷键标签。
///
///    自 1.1.0 起可用。
///
/// 不同前缀组合下的触发条件并不互相独立。例如 `ctrl+a` 与 `global:ctrl+a` 并非两条
/// 不同的快捷键，后设置的会覆盖先设置的。在该例中最终生效的是 `global:` 快捷键。
///
/// 可以同时指定多个前缀。例如 `global:unconsumed:ctrl+a=reload_config` 会让该快捷键
/// 全局生效，同时不消费输入，用于重新加载配置。
///
/// 在 macOS 上，该功能要求已授予 Ghostty 辅助功能权限。当指定了 `global:` 快捷键
/// 且 Ghostty 启动或重新加载配置时，Ghostty 会尝试请求这些权限。若权限未被授予，该
/// 快捷键不会生效。在 macOS 上，可在“系统设置 -> 隐私与安全性 -> 辅助功能”中找到
/// 这些权限。
///
/// 自 Ghostty 1.4.0 起，Linux 上的全局快捷键主要通过
/// [`vicinae-hotkey-v1`](https://github.com/vicinaehq/vicinae-wayland-protocols/tree/main/staging/vicinae-hotkey)
/// 协议实现，以下 Wayland 合成器与桌面环境开箱即可支持：
///
///   - Hyprland 0.56.0 及以上版本
///
/// 在 X11 上，或所用 Wayland 合成器/桌面环境不支持 `vicinae-hotkey-v1` 时，则改用
/// 应用更广泛的
/// [XDG 全局快捷键](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.GlobalShortcuts.html)
/// 协议。
///
/// 注意：XDG 全局快捷键依赖一个可用的 XDG Desktop Portal 实现，**且该实现须为配合
/// 所用桌面环境或合成器而设计**。请确认已安装正确的实现。
///
/// 已知支持 XDG 全局快捷键协议的桌面环境包括：
///
///  - KDE Plasma [5.27](https://kde.org/announcements/plasma/5/5.27.0/#wayland)
///    及以上版本，且已安装 `xdg-desktop-portal-kde`
///
///  - GNOME [48](https://release.gnome.org/48/#and-thats-not-all) 及以上版本，
///    且已安装 `xdg-desktop-portal-gnome`
///
///  - 0.56.0 之前版本的 Hyprland，且已安装 `xdg-desktop-portal-hyprland`。
///    **需要手动配置。** 请参照 [Hyprland Wiki](https://wiki.hypr.land/Configuring/Basics/Binds/#dbus-global-shortcuts)
///    中的步骤，正确设置基于 D-Bus 的全局快捷键。
///
/// 两种协议都未实现的桌面环境与合成器不支持全局快捷键，例如基于 wlroots 的合成器
/// Sway（参见[上游 issue](https://github.com/emersion/xdg-desktop-portal-wlr/issues/240)）
/// 和 COSMIC。
///
/// ## 链式动作
///
/// 一条快捷键可以对应多个动作：后续动作使用 `chain` 关键字指定。快捷键被触发时，
/// 所有链式动作会按顺序执行。语法为：
///
/// ```ini
/// keybind = ctrl+a=new_window
/// keybind = chain=goto_split:left
/// ```
///
/// 这会把 `ctrl+a` 绑定为先打开新窗口，再把焦点移到左侧分屏。每条 `chain` 记录都会
/// 向最近定义的那条快捷键追加一个动作。可以链接任意多个动作：
///
/// ```ini
/// keybind = ctrl+a=new_window
/// keybind = chain=goto_split:left
/// keybind = chain=toggle_fullscreen
/// ```
///
/// 链式动作不能带 `global:` 或 `unconsumed:` 之类的前缀。原快捷键上的标志适用于整条
/// 动作链。
///
/// 链式动作同样适用于按键序列，例如：
///
/// ```ini
/// keybind = ctrl+a>n=new_window
/// keybind = chain=goto_split:left
/// ````
///
/// 用于按键序列时，链式动作作用于该序列中最近定义的那条绑定。
///
/// 链式快捷键自 Ghostty 1.3.0 起可用。
///
/// ## 键位表
///
/// 还可以创建具名的快捷键集合，称为“键位表”（key table）。键位表必须被显式激活，其中
/// 的绑定才会生效。该机制可用于实现“复制模式”“vim 模式”等功能。概括地说，它可以实现
/// 模态键盘输入。
///
/// 键位表使用 `<table>/<binding>` 语法定义。其中 `<binding>` 就是上文所述的全部快捷键
/// 写法，`<table>` 是键位表的名称。表名可包含除 `/`、`=`、`+` 和 `>` 之外的任意字符，
/// 其中 `+` 和 `>` 为快捷键语法保留（分别用于修饰键组合与按键序列）。例如
/// `foo/ctrl+a=new_window` 会在名为 `foo` 的表中定义一条绑定。
///
/// 键位表通过绑定动作 `activate_key_table:<name>` 和 `deactivate_key_table` 激活与
/// 停用。还存在其他与键位表相关的绑定动作，完整列表见文档。这些动作是与键位表交互的
/// 主要方式。
///
/// 绑定查找从最内层的表向外进行，因此除非在内层表中显式解绑，默认表中的快捷键始终
/// 可用。
///
/// 键位表有一些特殊语法与处理方式：
///
///   * `<name>/`（不带绑定）用于定义并清空一个表，重置其全部快捷键与设置。
///
///   * 无法激活已经处于最内层的表，此类尝试会被忽略。不过只要不是最内层，同一个表可以
///     在栈中多次出现（例如 `A -> B -> A -> B` 有效，而 `A -> B -> B` 无效）。
///
///   * 可用 `activate_key_table_once:<name>` 以一次性模式激活某个表。一次性表在任何
///     非 catch-all 绑定被触发后会自动停用。
///
///   * 按键序列在表内同样有效：`foo/ctrl+a>ctrl+b=new_window`。若按下无效按键，序列
///     结束，但该表仍保持激活。
///
///   * 链式动作在表内同样有效，`chain` 关键字作用于该表中最近定义的那条绑定。例如
///     设置了 `table/ctrl+a=new_window` 后，可用 `chain=text:hello` 进行链接。
///     重要提示：`chain` 本身不加表名前缀，因为它作用于任意表中最近定义的那条绑定。
///
///   * `global:` 之类的前缀在表内同样有效：`foo/global:ctrl+a=new_window`。
///
/// 键位表自 Ghostty 1.3.0 起可用。
keybind: Keybinds = .{},

/// 在 Ghostty 内部重映射修饰键。这样可以在应用层面交换或重新指定修饰键，而不影响
/// 系统全局设置。
///
/// 格式为 `from=to`，其中 `from` 和 `to` 都是修饰键名。可以使用 `ctrl`、`alt`、
/// `shift`、`super`（macOS 上为 `cmd`/`command`）这类通用名称，也可以使用
/// `left_ctrl`、`right_alt` 等分左右的名称。
///
/// 该配置 **不会** 改变 Ghostty 之外的键盘布局或按键编码。例如在 macOS 上，即使把
/// `option` 重映射为 `ctrl`，`option+a` 仍可能产生 `å`。桌面环境通常在 Ghostty
/// 收到按键事件之前就已处理完键盘布局。
///
/// 示例：
///
///     key-remap = ctrl=super
///     key-remap = left_control=right_alt
///
/// 重要说明：
///
/// * 这是单向重映射。若把 `ctrl=super`，则物理 Ctrl 键表现为 Super，而 Super 键
///   仍然是 Super。
///
/// * 重映射不具有传递性。若同时设置 `ctrl=super` 和 `alt=ctrl`，按下 Alt 会产生
///   Ctrl，而 **不是** Super。
///
/// * 该配置同时影响快捷键匹配与终端输入编码，但 **不会** 影响键盘布局，也不会影响
///   按键在到达 Ghostty 之前如何被解释。例如在 macOS 上，即使把 `option` 重映射为
///   `ctrl`，`option+a` 仍可能产生 `å`。
///
/// * 通用修饰键（例如 `ctrl`）同时匹配左右两侧的物理键。若只想重映射其中一侧，请
///   使用分左右的名称（例如 `left_ctrl`）。
///
/// 还有一些边界场景的表现可能不符合直觉，但按该功能的设计属于预期行为：
///
/// * 在 macOS 上，主菜单中的快捷键会在任何重映射之前触发。这是因为菜单激活由 macOS
///   自身处理，发生在 Ghostty 收到按键事件之前。要绕开该问题，应先解绑相应菜单项，
///   再用所需的修饰键重新绑定。
///
/// 该配置可重复多次，以指定多组重映射。
@"key-remap": KeyRemapSet = .empty,

/// 窗口水平内边距。该配置在终端单元格与窗口左右边界之间添加内边距。取值以磅为单位，
/// 因此会按屏幕 DPI 适当缩放。
///
/// 若该值设得过大，屏幕将什么也渲染不出来，因为网格会被内边距完全挤压。取一个合理
/// 的值是用户自己的责任。若取值不合理，日志中会出现一条警告。
///
/// 在运行时更改该配置只会影响新建的终端，即新窗口、新标签页等。
///
/// 要为左右设置不同的内边距，可用逗号分隔两个数值。例如 `window-padding-x = 2,4`
/// 会把左内边距设为 2、右内边距设为 4。若希望左右取值相同，可只写一个值，例如
/// `window-padding-x = 2` 会把左右内边距都设为 2。
@"window-padding-x": WindowPadding = .{ .top_left = 2, .bottom_right = 2 },

/// 窗口垂直内边距。该配置在终端单元格与窗口上下边界之间添加内边距。取值以磅为单位，
/// 因此会按屏幕 DPI 适当缩放。
///
/// 若该值设得过大，屏幕将什么也渲染不出来，因为网格会被内边距完全挤压。取一个合理
/// 的值是用户自己的责任。若取值不合理，日志中会出现一条警告。
///
/// 在运行时更改该配置只会影响新建的终端，即新窗口、新标签页等。
///
/// 要为上下设置不同的内边距，可用逗号分隔两个数值。例如 `window-padding-y = 2,4`
/// 会把上内边距设为 2、下内边距设为 4。若希望上下取值相同，可只写一个值，例如
/// `window-padding-y = 2` 会把上下内边距都设为 2。
@"window-padding-y": WindowPadding = .{ .top_left = 2, .bottom_right = 2 },

/// 视口尺寸通常无法被单元格尺寸整除。此时列末与最后一行下方可能残留额外的内边距。
/// 若该项为 `true`，这些额外内边距会在四条边之间自动均衡，以减小某一侧的失衡。若为
/// `false`，左上角的网格单元会始终紧贴边缘，除其他 `window-padding` 选项所指定的
/// 内边距外没有额外留白。
///
/// 若其他 `window-padding` 字段已设置且该项为 `true`，两者仍会同时生效：先应用其他
/// 内边距——这可能影响实际存在多少个网格单元——最后再应用该均衡处理，以在给定视口
/// 尺寸与网格单元尺寸下平衡内边距。
///
/// 有效值为：
///
/// * `false` - 不做任何均衡。
/// * `true` - 均衡内边距，但对顶部内边距设上限，以免第一行上方留白过多。多出的部分
///   会挪到底部。
/// * `equal` - 在四条边上完全均等地均衡内边距，不对顶部内边距设上限。
///   （自 1.4.0 起可用）
@"window-padding-balance": WindowPaddingBalance = .false,

/// 窗口内边距区域的颜色。有效值为：
///
/// * `background` - 使用 `background` 中指定的背景色。
/// * `extend` - 延伸最邻近网格单元的背景色。
/// * `extend-always` - 与 "extend" 相同，但始终延伸，不应用下文所述那些会禁用延伸的
///   启发式判断。
///
/// "extend" 在某些场景下会被禁用。在主屏幕类程序中（即非 Neovim 之类的程序），若满足
/// 下列任一条件，颜色不会在垂直方向延伸：
///
/// * 最邻近的一行中存在使用默认背景色的单元格。其考虑是，此时默认背景色作为内边距
///   颜色看起来就很合适。
/// * 最邻近的一行是提示符行（需要 shell 集成）。其考虑是，提示符常包含 powerline
///   字形，延伸后观感不佳。
/// * 最邻近的一行包含完全贴合的 powerline 字符，这类字符延伸后观感不佳。
@"window-padding-color": WindowPaddingColor = .background,

/// 将渲染与屏幕刷新率同步。设为 true 可最大程度减少画面撕裂并使重绘与屏幕对齐，但
/// 可能带来输入延迟。设为 false 可最大化重绘频率，但可能出现撕裂，且在高负载下会
/// 占用更多 CPU 与电量。
///
/// 默认值为 true，因为在 macOS 上不同步的渲染可能引发内核崩溃（macOS 14.4+），并在
/// 通过 DisplayLink 等硬件连接外接显示器时引发性能问题。若希望把输入延迟降到最低，
/// 可在了解上述风险的前提下设为 false。
///
/// 在运行时更改该值只会影响新建的终端。
///
/// 该设置目前仅在 macOS 上受支持。
@"window-vsync": bool = true,

/// 若为 true，新建窗口会继承此前聚焦窗口的工作目录。若此前没有聚焦过任何窗口，则使用
/// 默认工作目录（即 `working-directory` 选项）。
@"window-inherit-working-directory": bool = true,

/// 若为 true，新建标签页会继承此前聚焦标签页的工作目录。若此前没有聚焦过任何标签页，
/// 则使用默认工作目录（即 `working-directory` 选项）。
@"tab-inherit-working-directory": bool = true,

/// 若为 true，新建分屏会继承此前聚焦分屏的工作目录。若此前没有聚焦过任何分屏，则使用
/// 默认工作目录（即 `working-directory` 选项）。
@"split-inherit-working-directory": bool = true,

/// 若为 true，新建窗口和标签页会继承此前聚焦窗口的字号。若此前没有聚焦过任何窗口，则
/// 使用默认字号。若为 false，则使用配置项 `font-size` 中指定的默认字号。
@"window-inherit-font-size": bool = true,

/// 配置对窗口装饰的偏好。该设置表达的是一种 _偏好_，实际的操作系统、桌面环境、窗口
/// 管理器等可能覆盖该偏好。Ghostty 会尽力遵循该偏好，但并非总能做到。
///
/// 有效值：
///
///  * `none`
///
///    禁用全部窗口装饰，不显示标题栏、边框等。在 macOS 上这还会禁用标签页（由系统
///    强制）。
///
///  * `auto`
///
///    根据检测到的当前操作系统与桌面环境偏好，自动选择客户端侧或服务端侧装饰。该选项
///    通常能让 Ghostty 在所用桌面上看起来最“原生”。
///
///  * `client`
///
///    优先使用客户端侧装饰。
///
///    自 1.1.0 起可用。
///
///  * `server`
///
///    优先使用服务端侧装饰。该值只在使用 GTK 的 Linux 上有意义，适用于 X11，或运行
///    在支持 `org_kde_kwin_server_decoration` 协议的合成器上的 Wayland（例如 KDE
///    Plasma，实际上几乎所有非 GNOME 桌面都支持该协议）。
///
///    若设为 `server` 但环境不支持服务端侧装饰，则改用客户端侧装饰。
///
///    自 1.1.0 起可用。
///
/// 默认值为 `auto`。
///
/// 出于向后兼容与便利考虑，该设置也接受布尔值 true 和 false。设为 `true` 等价于
/// `auto`，设为 `false` 等价于 `none`。这对主要使用不区分客户端侧与服务端侧装饰的
/// 系统（例如 macOS 和 Windows）的用户较为方便。
///
/// 可用 "toggle_window_decorations" 快捷键动作创建一个在运行时切换该设置的快捷键。
///
/// macOS：若只想隐藏标题栏而保留原生窗口边框和圆角，请改用
///        `macos-titlebar-style = hidden`。
@"window-decoration": WindowDecoration = .auto,

/// 用于应用窗口标题与标签页标题的字体。
///
/// 若该项未设置，将使用系统默认字体。
///
/// 注意：可以使用系统上的任意字体，该字体不必是等宽字体。
///
/// 在 macOS 上自 1.0.0 起可用，在 GTK 上自 1.1.0 起可用。
@"window-title-font-family": ?[:0]const u8 = null,

/// 显示在窗口副标题处的文本。有效值：
///
///   * `false` - 禁用副标题。
///   * `working-directory` - 把副标题设为该界面的工作目录。
///
/// 该功能仅在 GTK 上受支持。
///
/// 自 1.1.0 起可用。
@"window-subtitle": WindowSubtitle = .false,

/// 窗口所使用的主题。有效值：
///
///   * `auto` - 根据所配置的终端背景色判定主题。若 "theme" 配置分别设置了浅色与深色
///      主题，则该值无效，此时 "auto" 的行为等同于 "system"。
///   * `system` - 使用系统主题。
///   * `light` - 无论系统主题为何，都使用浅色主题。
///   * `dark` - 无论系统主题为何，都使用深色主题。
///   * `ghostty` - 使用 Ghostty 配置中指定的背景色与前景色。该值仅在 Linux 构建中
///     受支持。
///
/// 在 macOS 上，若 `macos-titlebar-style` 为 `tabs` 或 `transparent`，窗口主题会
/// 根据终端背景色的明度自动设定。这只作用于终端窗口，该设置对 Ghostty 中的非终端
/// 窗口仍然有效。
///
/// 该配置目前仅在 macOS 和 Linux 上受支持。
@"window-theme": WindowTheme = .auto,

/// 解释终端颜色时所使用的色彩空间。“终端颜色”指配置中指定的颜色，以及由直接色 SGR
/// 序列产生的颜色。
///
/// 有效值：
///
///   * `srgb` - 在 sRGB 色彩空间中解释颜色。这是默认值。
///   * `display-p3` - 在 Display P3 色彩空间中解释颜色。
///
/// 该设置目前仅在 macOS 上受支持。
@"window-colorspace": WindowColorspace = .srgb,

/// 窗口的初始尺寸。该尺寸默认以终端网格单元为单位。两个值都设置后才会生效，若只设置
/// 其中一个则会被忽略。
///
/// 目前尚不支持以像素指定尺寸，后续变更可能会支持。若未指定，应用运行时会自行决定
/// 某个默认尺寸。
///
/// 注意，窗口管理器可能对尺寸施加限制或直接覆盖尺寸。例如平铺式窗口管理器可能强制
/// 窗口取特定尺寸以适配其网格。对此 Ghostty 无能为力，但会尽力而为。
///
/// 大于屏幕尺寸的取值会被钳制到屏幕尺寸，可借此实现默认最大化的窗口尺寸。
///
/// 该配置不影响新建的标签页、分屏或其他嵌套的终端元素，只影响任何新窗口的初始尺寸。
/// 更改该值不会改变已创建窗口的尺寸，它只用于初始尺寸。
///
/// 缺陷：在使用 GTK 的 Linux 上，计算窗口尺寸时未能正确计入窗口装饰，因此网格尺寸
/// 不会与该配置完全一致。若禁用了窗口装饰（参见 `window-decoration`），则该配置会
/// 按预期工作。
///
/// 不允许小于 10 列 × 4 行的窗口。
@"window-height": u32 = 0,
@"window-width": u32 = 0,

/// 窗口的初始位置。该位置以像素为单位，相对于主显示器的左上角。两个值都设置后才会
/// 生效，若只设置其中一个则会被忽略。
///
/// 注意，窗口管理器可能对位置施加限制或直接覆盖位置。例如平铺式窗口管理器可能强制
/// 窗口取特定位置以适配其网格。对此 Ghostty 无能为力，但会尽力而为。
///
/// 另请注意，负值同样取决于操作系统与窗口管理器，有些窗口管理器可能不允许把窗口放到
/// 屏幕外。
///
/// 无效位置的处理方式因运行时而异，但通常会被钳制到最接近的有效位置。
///
/// 在 macOS 上，窗口位置相对于可见屏幕区域的左上角。这意味着若菜单栏可见，窗口会被
/// 放置在菜单栏下方。
///
/// 注意：该配置仅在 macOS 上受支持。GTK 运行时不支持设置窗口位置，因为窗口只能在
/// X11 中自行定位，Wayland 中不允许。
@"window-position-x": ?i16 = null,
@"window-position-y": ?i16 = null,

/// 是否启用窗口状态的保存与恢复。窗口状态包括位置、尺寸、标签页、分屏等。部分窗口
/// 状态需要 shell 集成才能保留，例如工作目录。更多信息参见 `shell-integration`。
///
/// 该配置有三个有效值：
///
///   * `default` 使用系统默认行为。在 macOS 上，只有应用被强制终止，或在“系统设置”
///     中做了全局配置时，才会保存状态。
///
///   * `never` 从不保存窗口状态。
///
///   * `always` 每次退出 Ghostty 时都保存窗口状态。
///
/// 若在 Ghostty 未运行时把该值改为 `never`，下次启动 Ghostty **不会** 恢复窗口状态。
///
/// 若在 Ghostty 未运行时把该值改为 `default`，且上次退出保存过状态，则下次启动
/// Ghostty 仍会恢复窗口状态。这是因为 Ghostty 无法得知上次退出是否属于强制保存
/// （macOS 不提供该信息）。
///
/// 若在 Ghostty 未运行时把该值改为会保存窗口状态的取值，此前的窗口状态不会被恢复，
/// 因为 Ghostty 只在启用该项时才会在退出时保存状态。
///
/// 默认值为 `default`。
///
/// 该配置目前仅在 macOS 上受支持，在 Linux 上无效。
@"window-save-state": WindowSaveState = .default,

/// 按聚焦界面单元格尺寸的离散步长调整窗口大小。若禁用该项，界面按像素步长调整大小。
/// 目前仅在 macOS 上受支持。
@"window-step-resize": bool = false,

/// 新建标签页的位置。有效值：
///
///   * `current` - 把新标签页插入到当前聚焦标签页之后；若没有聚焦的标签页，则插入
///     到末尾。
///
///   * `end` - 把新标签页插入到标签页列表末尾。
@"window-new-tab-position": WindowNewTabPosition = .current,

/// 是否显示标签栏。
///
/// 有效值：
///
///  - `always`
///
///    始终显示标签栏，即使只有一个标签页。
///
///    自 1.2.0 起可用。
///
///  - `auto` *（默认值）*
///
///    自动显示与隐藏标签栏。仅当存在两个或更多标签页时才显示标签栏。
///
///  - `never`
///
///    从不显示标签栏。此时只能通过标签页总览或快捷键动作访问标签页。
///
/// 目前仅在 Linux（GTK）上受支持。
@"window-show-tab-bar": WindowShowTabBar = .auto,

/// 窗口标题栏的背景色。仅当 window-theme 设为 ghostty 时才生效。目前仅在 GTK 应用
/// 运行时中受支持。
///
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
@"window-titlebar-background": ?Color = null,

/// 窗口标题栏的前景色。仅当 window-theme 设为 ghostty 时才生效。目前仅在 GTK 应用
/// 运行时中受支持。
///
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
@"window-titlebar-foreground": ?Color = null,

/// 控制何时在分屏上显示拖拽手柄，以便用鼠标重新排布分屏。
///
/// 有效值：
///
///  - `always`
///
///    始终显示拖拽手柄，即使只有一个分屏。
///
///  - `auto` *（默认值）*
///
///    自动显示与隐藏拖拽手柄。
///
///    在 Linux 上，仅当存在两个或更多分屏时才显示手柄。
///
///    在 macOS 上，仅当处于 **全屏** 模式且只有一个分屏时才隐藏手柄，其余情况下
///    指针悬停时会显示。
///
///  - `never`
///
///    从不显示拖拽手柄。此时无法用鼠标重新排布分屏。
///
/// 自 1.4.0 起可用。
@"drag-handle": DragHandle = .auto,

/// 控制何时显示尺寸提示浮层。尺寸提示浮层是一个短暂出现的弹出框，在调整界面大小时
/// 显示终端的尺寸。可选值为：
///
///   * `always` - 始终显示尺寸提示浮层。
///   * `never` - 从不显示尺寸提示浮层。
///   * `after-first` - 界面首次创建时不显示浮层，但此后若调整界面大小则会显示。
///
/// 默认值为 `after-first`。
@"resize-overlay": ResizeOverlay = .@"after-first",

/// 若已启用尺寸提示浮层，该配置控制浮层的位置。可选值为：
///
///   * `center`
///   * `top-left`
///   * `top-center`
///   * `top-right`
///   * `bottom-left`
///   * `bottom-center`
///   * `bottom-right`
///
/// 默认值为 `center`。
@"resize-overlay-position": ResizeOverlayPosition = .center,

/// 若已启用尺寸提示浮层，该配置控制浮层在屏幕上显示多久后隐藏。默认值为四分之三秒，
/// 即 750 毫秒。
///
/// 时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
/// 相加得到总时长。
///
/// 允许的时间单位如下：
///
///   * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
///   * `d` - 一个 SI 日，即 86400 秒。
///   * `h` - 一小时，即 3600 秒。
///   * `m` - 一分钟，即 60 秒。
///   * `s` - 一秒。
///   * `ms` - 一毫秒，即 0.001 秒。
///   * `us` 或 `µs` - 一微秒，即 0.000001 秒。
///   * `ns` - 一纳秒，即 0.000000001 秒。
///
/// 示例：
///   * `1h30m`
///   * `45s`
///
/// 单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
/// 避免，后续更新可能不再允许。
///
/// 最大值为 `584y 49w 23h 34m 33s 709ms 551µs 615ns`，超过该值会被钳制到最大值。
///
/// 自 1.0.0 起可用
@"resize-overlay-duration": Duration = .{ .duration = 750 * std.time.ns_per_ms },

/// 若为 true，在存在多个分屏窗格时，鼠标所在的窗格即为聚焦窗格。该配置只作用于当前
/// 聚焦的窗口，例如把鼠标移到未聚焦窗口中的某个分屏上，并不会聚焦该分屏，也不会把
/// 窗口置于前台。
///
/// 默认值为 false。
@"focus-follows-mouse": bool = false,

/// 是否允许终端中运行的程序读写系统剪贴板（便于检索：OSC 52）。默认行为是在询问
/// 用户后允许读取剪贴板，并无条件允许写入。
///
/// 有效值为：
///
///   * `ask`
///   * `allow`
///   * `deny`
@"clipboard-read": ClipboardAccess = .ask,
@"clipboard-write": ClipboardAccess = .allow,

/// 去除复制到剪贴板的数据中的尾随空白。该配置不影响通过 `clipboard-write` 送入剪贴板
/// 的数据，且只作用于含有其他字符的行的尾随空白。完全空白的行始终会被去除空白。
@"clipboard-trim-trailing-spaces": bool = true,

/// 在粘贴看起来不安全的文本前要求确认。这有助于防范“复制粘贴攻击”——用户可能因粘贴
/// 含换行的文本而意外执行了不安全的命令。
@"clipboard-paste-protection": bool = true,

/// 若为 true，括号粘贴被视为安全。默认情况下括号粘贴即被视为安全。“括号”粘贴指在
/// 运行中的程序启用了括号粘贴模式时进行的粘贴（该模式由运行中的程序设置，而非终端
/// 模拟器）。
@"clipboard-paste-bracketed-safe": bool = true,

/// 启用或禁用标题上报（CSI 21 t）。该转义序列允许运行中的程序查询终端标题。这是一个
/// 常见的安全问题，因此默认禁用。
///
/// 警告：该功能轻则泄露敏感信息，重则可导致任意代码执行（配合精心构造的恶意标题以及
/// 少量用户交互）。
///
/// 自 1.0.1 起可用。
@"title-report": bool = false,

/// 每个终端屏幕可用于图像数据（例如 Kitty 图像协议）的总字节数。最大值为
/// 4,294,967,295（4GiB），默认值为 320MB。若设为零，则所有图像协议都会被禁用。
///
/// 主屏幕与备用屏幕各自独立计算该值，因此每个界面的实际上限是该值的两倍。
@"image-storage-limit": u32 = 320 * 1000 * 1000,

/// 是否自动把选中文本复制到剪贴板。设为 `true` 时优先复制到选区剪贴板，否则复制到
/// 系统剪贴板。
///
/// 设为 `clipboard` 时，文本会同时复制到选区剪贴板和系统剪贴板。
///
/// 即使该项为 `false`，中键主选区粘贴（参见 `middle-click-action`）默认仍然启用。
/// 其读取的剪贴板遵循该设置：取值为 `true`（或 `false`）时读取选区剪贴板（在没有
/// 选区剪贴板的平台上回退到系统剪贴板）；取值为 `clipboard` 时读取系统剪贴板。
///
/// 在 Linux 和 macOS 上默认值为 true。
@"copy-on-select": CopyOnSelect = switch (builtin.os.tag) {
    .linux => .true,
    .macos => .true,
    else => .false,
},

/// 用户在终端界面上点按右键时执行的动作。
///
/// 有效值：
///   * `context-menu` - 显示快捷菜单。
///   * `paste` - 粘贴剪贴板内容。
///   * `copy` - 把选中文本复制到剪贴板。
///   * `copy-or-paste` - 若存在选区，则把选中文本复制到剪贴板；否则粘贴剪贴板内容。
///   * `ignore` - 什么也不做，忽略右键点按。
///
/// 默认值为 `context-menu`。
@"right-click-action": RightClickAction = .@"context-menu",

/// 用户在终端界面上点按中键时执行的动作。
///
/// 有效值：
///   * `primary-paste` - 按 `copy-on-select` 的设定，从选区剪贴板（或系统剪贴板）
///      粘贴。
///   * `ignore` - 什么也不做，忽略中键点按。
///
/// 默认值为 `primary-paste`。
@"middle-click-action": MiddleClickAction = .@"primary-paste",

/// 两次点按之间的毫秒数阈值，用于判定后一次点按属于重复点按（双击、三击等）还是一次
/// 全新的单击。取值为零时使用平台特定的默认值。macOS 上的默认值由系统设置决定，其他
/// 平台上为 500 毫秒。
@"click-repeat-interval": u32 = 0,

/// 要读取的额外配置文件。该配置可重复多次以读取多个配置文件，配置文件本身也可以再
/// 加载更多配置文件。路径相对于包含该 `config-file` 指令的文件；若通过命令行参数
/// 指定，则路径相对于当前工作目录。
///
/// 在文件路径前加上 ? 字符，可在文件不存在时不报错。若要引入以字面量 ? 开头的文件，
/// 请把文件路径用双引号（"）括起来。
///
/// 不允许出现循环引用。若检测到循环，会记录一条错误并忽略该配置文件。
///
/// 配置文件在其定义所在的配置之后按定义顺序加载。**这一点非常微妙但十分重要。**
/// 换句话说：配置文件要到整份配置加载完毕之后才会生效。例如下面这份配置：
///
/// ```
/// config-file = "foo"
/// a = 1
/// ```
///
/// 若 "foo" 中包含 `a = 2`，则 `a` 的最终值为 2，因为 `foo` 在配置了嵌套
/// `config-file` 值的那份配置文件之后加载。
@"config-file": RepeatablePath = .{},

/// 该项为 true 时会加载默认的配置文件路径。目前默认配置文件路径只有 XDG 配置路径
/// （$XDG_CONFIG_HOME/ghostty/config.ghostty）。
///
/// 该项为 false 时不会加载默认配置路径。该设计直接面向从命令行使用 Ghostty 且希望
/// 把外部影响降到最低的场景。
///
/// 这是一个仅限命令行的配置。在配置文件中设置该项不会有任何效果——不算错误，但也不会
/// 起作用。该配置只能通过命令行参数设置。
@"config-default-files": bool = true,

/// 关闭界面前先行确认。
///
/// 默认值为 `true`。若设为 `false`，界面会直接关闭而不作任何确认。该项还可设为
/// `always`，此时无论 shell 集成是否报告有进程在运行，关闭界面时都会要求确认。
@"confirm-close-surface": ConfirmCloseSurface = .true,

/// 最后一个界面关闭后是否退出应用。
///
/// 在 macOS 上默认值为 `false`，因为这是 macOS 应用的标准行为。在 Linux 上默认值为
/// `true`，因为这通常更符合预期。
///
/// 在 Linux 上，若该项为 `true`，Ghostty 可以在最后一个窗口关闭后延迟一段可配置的
/// 时间再完全退出。参见 `quit-after-last-window-closed-delay` 的说明。
@"quit-after-last-window-closed": bool = builtin.os.tag == .linux,

/// 控制最后一个打开的界面关闭后 Ghostty 还会继续运行多久。仅当
/// `quit-after-last-window-closed` 也设为 `true` 时才有效。
///
/// 该配置的最小值为 `1s`，低于该值会被钳制到 `1s`。
///
/// 时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
/// 相加得到总时长。
///
/// 允许的时间单位如下：
///
///   * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
///   * `d` - 一个 SI 日，即 86400 秒。
///   * `h` - 一小时，即 3600 秒。
///   * `m` - 一分钟，即 60 秒。
///   * `s` - 一秒。
///   * `ms` - 一毫秒，即 0.001 秒。
///   * `us` 或 `µs` - 一微秒，即 0.000001 秒。
///   * `ns` - 一纳秒，即 0.000000001 秒。
///
/// 示例：
///   * `1h30m`
///   * `45s`
///
/// 单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
/// 避免，后续更新可能不再允许。
///
/// 最大值为 `584y 49w 23h 34m 33s 709ms 551µs 615ns`，超过该值会被钳制到最大值。
///
/// 默认情况下 `quit-after-last-window-closed-delay` 未设置，若
/// `quit-after-last-window-closed` 为 `true`，Ghostty 会在最后一个窗口关闭后立即
/// 退出。
///
/// 仅在 Linux 上实现。
@"quit-after-last-window-closed-delay": ?Duration = null,

/// 控制运行 Ghostty 时是否创建初始窗口。注意，若 `quit-after-last-window-closed` 为
/// `true` 且已设置 `quit-after-last-window-closed-delay`，则把 `initial-window` 设为
/// `false` 意味着：若始终没有创建任何窗口，Ghostty 会在所配置的延迟后退出。仅在
/// Linux 和 macOS 上实现。
@"initial-window": bool = true,

/// 撤销操作保持可用的时长。超过该时长后，该操作会从撤销栈中移除，无法再撤销。
///
/// 默认值为 5 秒。
///
/// 该超时按操作分别计算，即执行多个操作时，每个操作各有自己的超时。新操作不会重置
/// 此前操作的超时。
///
/// 把超时设为零实际上会禁用撤销操作。无法设置无限超时，但可以设置一个很大的超时值
/// （年这一量级）来实际上取消超时。强烈不建议这样做，因为这会使撤销栈无限增长、内存
/// 占用无上限地增加，并导致终端会话永远无法真正退出。
///
/// 时长写作一串数字加时间单位的组合，数字与单位之间允许有空白。各个数字与单位会
/// 相加得到总时长。
///
/// 允许的时间单位如下：
///
///   * `y` - 365 个 SI 日，即 8760 小时，即 31536000 秒。不对闰年或闰秒作任何调整。
///   * `d` - 一个 SI 日，即 86400 秒。
///   * `h` - 一小时，即 3600 秒。
///   * `m` - 一分钟，即 60 秒。
///   * `s` - 一秒。
///   * `ms` - 一毫秒，即 0.001 秒。
///   * `us` 或 `µs` - 一微秒，即 0.000001 秒。
///   * `ns` - 一纳秒，即 0.000000001 秒。
///
/// 示例：
///   * `1h30m`
///   * `45s`
///
/// 单位可以重复出现并相加，这意味着 `1h1h` 等价于 `2h`。该写法容易造成困惑，应予
/// 避免，后续更新可能不再允许。
///
/// 该配置仅在 macOS 上受支持。Linux 完全不支持撤销操作，因此该配置无效。
///
/// 自 1.2.0 起可用。
@"undo-timeout": Duration = .{ .duration = 5 * std.time.ns_per_s },

/// “快速”终端窗口的位置。要了解快速终端的更多信息，参见 `toggle_quick_terminal`
/// 绑定动作的说明。
///
/// 有效值为：
///
///   * `top` - 终端出现在屏幕顶部。
///   * `bottom` - 终端出现在屏幕底部。
///   * `left` - 终端出现在屏幕左侧。
///   * `right` - 终端出现在屏幕右侧。
///   * `center` - 终端出现在屏幕中央。
///
/// 在 macOS 上，更改该配置需要完全重启 Ghostty。
///
/// 注意：切换快速终端没有默认快捷键。要启用该功能，请把 `toggle_quick_terminal`
/// 动作绑定到某个按键。
@"quick-terminal-position": QuickTerminalPosition = .top,

/// 快速终端的尺寸。
///
/// 尺寸既可以写成屏幕尺寸（高度/宽度）的百分比，也可以写成以像素为单位的绝对值。
/// 百分比值以 `%` 结尾（例如 `20%`），像素值以 `px` 结尾（例如 `300px`）。不带后缀
/// 的裸数值属于配置错误。
///
/// 只指定一个尺寸时，该参数作用于快速终端的 *主轴*，主轴由其位置决定：置于顶部或底部
/// 时主轴为高度，置于左侧或右侧时为宽度。居中放置的快速终端，其主轴取决于显示器方向：
/// 横向显示器上为高度，纵向显示器上为宽度。
///
/// 对于非居中放置的快速终端，除非用逗号（`,`）分隔再指定第二个尺寸参数，否则 *次轴*
/// 会取最大值。百分比与像素尺寸可以混用：例如置于顶部的快速终端设为 `50%,500px`，
/// 则高度为屏幕的一半，宽度为 500 像素。
///
/// 自 1.2.0 起可用。
@"quick-terminal-size": QuickTerminalSize = .{},

/// 快速终端窗口所处的层级。层级越高，快速终端可能遮挡的窗口越多。
///
/// 有效值为：
///
///  * `overlay`
///
///    快速终端显示在所有窗口之前。
///
///  * `top`（默认值）
///
///    快速终端显示在普通窗口之前，但位于锁屏等全屏浮层之后。
///
///  * `bottom`
///
///    快速终端显示在普通窗口之后，但位于壁纸及背景层其他窗口之前。
///
///  * `background`
///
///    快速终端显示在所有窗口之后。
///
/// 仅限 GTK Wayland。
///
/// 自 1.2.0 起可用。
@"gtk-quick-terminal-layer": QuickTerminalLayer = .top,
/// 快速终端窗口的命名空间。
///
/// 这是一个标识符，供 Wayland 合成器和/或脚本用于判定层表面（layer surface）的类型，
/// 并可据此施加特定效果。
///
/// 仅限 GTK Wayland。
///
/// 自 1.2.0 起可用。
@"gtk-quick-terminal-namespace": [:0]const u8 = "ghostty-quick-terminal",

/// 快速终端应出现在哪个屏幕上。
///
/// 有效值为：
///
///  * `main` - 操作系统推荐作为主屏幕的那个屏幕。在 macOS 上即当前接收键盘输入的
///    屏幕。该屏幕由操作系统定义，而非由 Ghostty 选择。
///
///  * `mouse` - 鼠标当前悬停所在的屏幕。
///
///  * `macos-menu-bar` - 在 macOS 显示设置中包含菜单栏的那个屏幕。这一点略易混淆，
///    因为 macOS 上每个屏幕都有菜单栏，但此处指的是包含主菜单栏的那个屏幕。
///
/// 默认值为 `main`，因为这是操作系统推荐的屏幕。
///
/// 在 macOS 上，`macos-menu-bar` 使用包含菜单栏的屏幕。在 Linux/Wayland 上，
/// `macos-menu-bar` 等同于 `main`。
///
/// 注意：在 Linux 上并不存在通用的“主”显示器概念。Ghostty 会优先使用合成器上报的
/// 主输出，若无法解析出主输出，则回退到 GDK 上报的第一个显示器。
@"quick-terminal-screen": QuickTerminalScreen = .main,

/// 快速终端进入与退出动画的时长（以秒为单位）。设为 0 可完全禁用动画。该项可在运行时
/// 更改。
///
/// 仅在 macOS 上实现。
@"quick-terminal-animation-duration": f64 = 0.2,

/// 当焦点转移到其他窗口时自动隐藏快速终端。设为 false 可让快速终端在失去焦点后仍保持
/// 打开。
///
/// 在 macOS 上默认为 true，在 Linux/BSD 上默认为 false。这是因为 Linux 上的全局快捷键
/// 需要系统层面的配置，可及性远不如 macOS，因此更倾向于让快速终端保持打开直到用户完成
/// 任务。该默认值未来可能变化。
@"quick-terminal-autohide": bool = switch (builtin.os.tag) {
    .linux => false,
    .macos => true,
    else => false,
},

/// 该配置决定在 macOS 各个 Space 之间切换时快速终端的行为。macOS 的 Space 是虚拟桌面，
/// 可手动创建，也会在应用进入全屏模式时自动创建。
///
/// 有效值为：
///
///  * `move` - 切换到其他 Space 时，快速终端也一并移动到当前 Space。
///
///  * `remain` - 快速终端只停留在最初打开它的那个 Space 中，切换到其他 Space 时不会
///    跟随。
///
/// 默认值为 `move`。
///
/// 仅在 macOS 上实现。在 Linux 上其行为始终等同于 `move`。
///
/// 自 1.1.0 起可用。
@"quick-terminal-space-behavior": QuickTerminalSpaceBehavior = .move,

/// 决定快速终端在何种情形下接收键盘输入。各选项行为的详细说明参见对应的
/// [Wayland 文档](https://wayland.app/protocols/wlr-layer-shell-unstable-v1#zwlr_layer_surface_v1:enum:keyboard_interactivity)。
///
/// > [!NOTE]
/// > 各选项的具体行为在不同合成器上可能差异显著——请在自己的系统上实测，找到合适的
/// > 取值。
///
/// 有效值为：
///
///  * `none`
///
///    快速终端不接收任何键盘输入。
///
///  * `on-demand`（默认值）
///
///    仅在快速终端聚焦时接收键盘输入。
///
///  * `exclusive`
///
///    快速终端始终接收键盘输入，即使当前聚焦的是其他窗口。
///
/// 仅在 Linux Wayland 上有效。在 macOS 上其行为始终等同于 `on-demand`。
///
/// 自 1.2.0 起可用。
@"quick-terminal-keyboard-interactivity": QuickTerminalKeyboardInteractivity = .@"on-demand",

/// 是否启用 shell 集成的自动注入。shell 集成通过下列特性大幅提升终端使用体验：
///
///   * 上报工作目录，使新建标签页、分屏能继承前一个终端的工作目录。
///
///   * 标记提示符，使 "jump_to_prompt" 快捷键可用。
///
///   * 停留在提示符处时，关闭终端不会再要求确认。
///
///   * 使用复杂提示符时调整窗口大小，重绘效果通常好得多。
///
/// 允许的取值为：
///
///   * `none` - 不做任何自动注入。仍可手动配置 shell 来启用集成。
///
///   * `detect` - 根据文件名检测所用 shell。
///
///   * `bash`、`elvish`、`fish`、`nushell`、`zsh` - 使用指定 shell 的注入方案。
///
/// 默认值为 `detect`。
@"shell-integration": ShellIntegration = .detect,

/// 要启用的 shell 集成特性。这些特性要求已加载 Ghostty 的 shell 集成，可通过
/// shell-integration 自动加载，也可手动加载。
///
/// 格式为以逗号分隔的待启用特性列表。在特性前加 `no-` 前缀表示禁用该特性。省略的特性
/// 采用其默认值，因此不需要的特性必须显式禁用。也可以用 `true` 或 `false` 一次性
/// 开启或关闭全部特性。
///
/// 示例：`cursor`、`no-cursor`、`sudo`、`no-sudo`、`title`、`no-title`
///
/// 可用特性：
///
///   * `cursor` - 在提示符处把光标设为竖线。
///
///   * `sudo` - 设置 sudo 包装器以保留 terminfo。
///
///   * `title` - 通过 shell 集成设置窗口标题。
///
///   * `ssh-env` - 启用 SSH 环境变量兼容。连接远程主机时自动把 TERM 从
///     `xterm-ghostty` 转换为 `xterm-256color`，并传递 COLORTERM、TERM_PROGRAM 和
///     TERM_PROGRAM_VERSION。远程主机是否接受这些变量，取决于其 sshd_config 是否
///     允许这些变量。
///     （自 1.2.0 起可用）
///
///   * `ssh-terminfo` - 启用在远程主机上自动安装 terminfo。连接到缺少 Ghostty
///     terminfo 条目的主机时，尝试用 `infocmp` 和 `tic` 安装该条目。要求本地有
///     `infocmp`、远程主机上有 `tic`。terminfo 在某台远程主机上安装完成后会被自动
///     “缓存”，以免重复安装。如有需要，可用 `+ssh-cache` 命令行动作并配合各种参数
///     手动管理安装缓存。
///     （自 1.2.0 起可用）
///
///   * `path` - 把 Ghostty 的可执行文件目录加入 PATH。即使 shell 初始化脚本重置了
///     PATH，这也能确保 `ghostty` 命令在 shell 中可用。在 PATH 常被系统脚本覆盖的
///     macOS 上尤其有用。仅在该目录尚未存在于 PATH 中时才会加入。
///
/// 各 SSH 特性彼此独立，也可组合使用以获得最佳体验：同时启用 `ssh-env` 与
/// `ssh-terminfo` 时，Ghostty 会在远程主机上安装自己的 terminfo 并使用
/// `xterm-ghostty` 作为 TERM；若 terminfo 安装失败，则回退为 `xterm-256color`
/// 并配合相应环境变量。
@"shell-integration-features": ShellIntegrationFeatures = .{},

/// 命令面板中的自定义条目。
///
/// 每个条目需要标题、对应的动作，以及可选的描述。每个字段都应以字段名、冒号（`:`）
/// 开头，随后是指定的值。动作的语法与快捷键动作完全相同。字段之间的空白会被忽略。
///
/// 若需要在值中嵌入逗号或其他特殊字符，请把该值用双引号括起来，它会被当作 Zig 字符串
/// 字面量解析。若需要在值的开头或结尾包含空白，同样可以这样处理。关于字符串字面量的
/// 更多信息，参见 [Zig 文档](https://ziglang.org/documentation/master/#Escape-Sequences)。
/// 注意不支持多行字符串字面量。
///
/// 字段名两侧不能使用双引号。
///
/// ```ini
/// command-palette-entry = title:Reset Font Style, action:csi:0m
/// command-palette-entry = title:Crash on Main Thread,description:Causes a crash on the main (UI) thread.,action:crash:main
/// command-palette-entry = title:Focus Split: Right,description:"Focus the split to the right, if it exists.",action:goto_split:right
/// command-palette-entry = title:"Ghostty",description:"Add a little Ghostty to your terminal.",action:"text:\xf0\x9f\x91\xbb"
/// ```
///
/// command-palette-entry 还可指定一些额外的特殊值：
///
///   * `command-palette-entry=clear` 会清除所有命令条目。警告：这会移除在此之前的
///     **全部** 条目，包括默认条目。自 1.4.0 起可用
///
/// 默认情况下，命令面板会预置大多数在交互场景中有用、但没有便捷或易记快捷键的动作。
/// 把该项设为空值即可恢复默认条目：
///
/// ```ini
/// command-palette-entry =
/// ```
///
/// 自 1.2.0 起可用。
@"command-palette-entry": RepeatableCommand = .{},

/// 设置请求颜色信息的 OSC 序列的上报格式。Ghostty 目前支持 OSC 10（前景色）、
/// OSC 11（背景色）和 OSC 4（256 色调色板）查询，默认上报的是放大后的 RGB 值，
/// 每个分量占 16 位。多数终端都采用这种上报方式。不过某些旧程序可能需要 8 位、未放大
/// 的分量。Ghostty 也支持完全关闭上报。各分量为小写十六进制值。
///
/// 允许的取值为：
///
///   * `none` - OSC 4/10/11 查询不返回任何回复
///
///   * `8-bit` - 颜色分量以未放大形式返回，例如 `rr/gg/bb`
///
///   * `16-bit` - 颜色分量以放大形式返回，例如 `rrrr/gggg/bbbb`
///
/// 默认值为 `16-bit`。
@"osc-color-report-format": OSCColorReportFormat = .@"16-bit",

/// 若为 true，允许在终端中使用 “KAM” 模式（ANSI 模式 2）。KAM 会应程序请求禁用键盘
/// 输入。该特性并不常见，不建议启用。此处不再进一步说明：需要 KAM 的人自然知道自己
/// 需要它；若不确定是否需要 KAM，那就是不需要。
@"vt-kam-allowed": bool = false,

/// 在默认着色器之后运行的自定义着色器。取值为指向 GLSL 语法着色器的文件路径，各平台
/// 通用。
///
/// 警告：无效的着色器可能让 Ghostty 无法使用，例如导致窗口完全变黑。若出现这种情况，
/// 可取消该配置以禁用着色器。
///
/// 自定义着色器支持基于 Shadertoy 着色器并与之兼容。着色器应定义 `mainImage` 函数，
/// 可用的 uniform 大体与 Shadertoy 一致，另有一些注意事项和 Ghostty 特有的扩展。
///
/// 着色器可用的 uniform 如下：
///
///  * `sampler2D iChannel0` - 输入纹理。
///
///    该纹理包含当前的终端画面。若指定了多个自定义着色器，前一个着色器的输出会写入
///    该纹理，从而可以叠加多种效果。
///
///  * `vec3 iResolution` - 输出纹理尺寸，`[width, height, 1]`（单位为像素）。
///
///  * `float iTime` - 自渲染第一帧起经过的秒数。
///
///  * `float iTimeDelta` - 自渲染上一帧起经过的秒数。
///
///  * `float iFrameRate` - 平均帧率。（目前不支持）
///
///  * `int iFrame` - 迄今已渲染的帧数。
///
///  * `float iChannelTime[4]` - 视频或声音输入的当前时间。（不适用）
///
///  * `vec3 iChannelResolution[4]` - 4 个输入采样器的分辨率。
///
///    目前只存在 `iChannel0`，且 `iChannelResolution[0]` 与 `iResolution` 相同。
///
///  * `vec4 iMouse` - 鼠标输入信息。（目前不支持）
///
///  * `vec4 iDate` - 日期/时间信息。（目前不支持）
///
///  * `float iSampleRate` - 音频采样率。（不适用）
///
/// Ghostty 特有的扩展：
///
///  * `vec4 iCurrentCursor` - 终端光标信息。
///
///    - `iCurrentCursor.xy` 是当前光标的 -X、+Y 角点。
///    - `iCurrentCursor.zw` 是当前光标的宽度和高度。
///
///  * `vec4 iPreviousCursor` - 上一个终端光标的信息。
///
///  * `vec4 iCurrentCursorColor` - 终端光标的颜色。
///
///  * `vec4 iPreviousCursorColor` - 上一个终端光标的颜色。
///
///  * `vec4 iCurrentCursorStyle` - 终端光标的样式
///
///    为各种光标样式定义了便于使用的宏：
///
///    - `CURSORSTYLE_BLOCK` 或 `0`
///    - `CURSORSTYLE_BLOCK_HOLLOW` 或 `1`
///    - `CURSORSTYLE_BAR` 或 `2`
///    - `CURSORSTYLE_UNDERLINE` 或 `3`
///    - `CURSORSTYLE_LOCK` 或 `4`
///
///  * `vec4 iPreviousCursorStyle` - 上一个终端光标的样式
///
///  * `vec4 iCursorVisible` - 终端光标的可见性。
///
///  * `float iTimeCursorChange` - 终端光标变化的时间戳。
///
///    当终端光标改变位置或颜色时，该值会被设为与 `iTime` uniform 相同的时间，因此可用
///    `iTime` 减去它来计算自变化以来经过的时间。
///
///  * `float iTimeFocus` - 界面上次获得焦点时的时间戳。
///
///    界面获得焦点时，该值会被设为 `iTime` 的当前值，其机制与 `iTimeCursorChange`
///    类似。因此可用 `iTime - iTimeFocus` 计算自获得或失去焦点以来经过的时间。可借此
///    实现终端重新获得焦点时重新开始的动画。
///
///  * `int iFocus` - 界面当前的焦点状态。
///
///    界面聚焦时为 1.0，未聚焦时为 0.0。着色器可据此识别未聚焦状态，避免因偶发的
///    “欺骗性帧”（例如按下修饰键、在未聚焦分屏上悬停链接）带来的大时间差而产生动画
///    瑕疵。可用 `iFocus > 0` 判断界面当前是否聚焦。
///
///  * `vec3 iPalette[256]` - 256 色终端调色板。
///
///    终端调色板全部 256 种颜色的 RGB 值，归一化到 [0.0, 1.0]。索引 0-15 为 ANSI
///    颜色，16-231 为 6x6x6 色立方，232-255 为灰阶颜色。
///
///  * `vec3 iBackgroundColor` - 终端背景色（RGB）。
///
///  * `vec3 iForegroundColor` - 终端前景色（RGB）。
///
///  * `vec3 iCursorColor` - 终端光标颜色（RGB）。
///
///  * `vec3 iCursorText` - 终端光标处文本的颜色（RGB）。
///
///  * `vec3 iSelectionBackgroundColor` - 选区背景色（RGB）。
///
///  * `vec3 iSelectionForegroundColor` - 选区前景色（RGB）。
///
/// 若着色器编译失败，该着色器会被忽略。与着色器编译相关的错误不会作为配置错误呈现，
/// 只会出现在日志中，因为着色器编译发生在配置加载之后、在专用渲染线程上。若要交互式
/// 开发着色器，可使用 [shadertoy.com](https://shadertoy.com)。
///
/// 该配置可重复多次以加载多个着色器，着色器会按指定顺序运行。
///
/// 该配置可在运行时更改，并作用于所有已打开的终端。
@"custom-shader": RepeatablePath = .{},

/// 若为 `true`（默认值），使用自定义着色器时聚焦的终端界面会运行一个动画循环。这会
/// 略微增加 CPU 占用（通常不到 10%），但可让着色器产生动画效果。该循环仅在存在自定义
/// 着色器且终端处于聚焦状态时运行。
///
/// 若设为 `false`，终端与自定义着色器只在终端有更新时才渲染。这样效率更高，但着色器
/// 不会产生动画。
///
/// 该项还可设为 `always`，此时无论终端是否聚焦都会始终运行动画循环。该循环仍然只在
/// 使用自定义着色器时运行。注意这会使每个终端界面占用更多 CPU，具体开销取决于着色器
/// 和终端的使用方式，可能相当可观。
///
/// 该配置可在运行时更改，并作用于所有已打开的终端。
@"custom-shader-animation": CustomShaderAnimation = .true,

/// 在运行时支持响铃的前提下要启用的响铃特性。并非所有特性在所有运行时上都可用。格式为
/// 以逗号分隔的待启用特性列表。在特性前加 `no-` 前缀表示禁用该特性，省略的特性采用其
/// 默认值。
///
/// 有效值为：
///
///  * `system`
///
///    请系统通过内置功能提醒用户。其表现可能是视听效果、通知，或完全是别的形式。要改变
///    这些效果需修改系统设置，例如 GNOME 中的 “声音 > 提醒声音”，或 KDE Plasma 中的
///    “辅助功能 > 系统响铃”。
///
///    在 macOS 上，该特性会播放系统提示音。
///
///  * `audio`
///
///    播放自定义声音。（在 macOS 上自 1.3.0 起可用）
///
///  * `attention` *（默认启用）*
///
///    在 Ghostty 未聚焦时请求用户注意，直到它重新获得焦点。在 macOS 上，程序坞中的
///    应用图标会跳动一次。在 Linux 上，具体行为取决于桌面环境和/或窗口管理器/合成器：
///
///    - 在 KDE 上，任务栏中桌面图标的背景会高亮；
///
///    - 在 GNOME 上，可能收到一条通知，点按后会把 Ghostty 窗口带到焦点；
///
///    - 在 Sway 上，窗口可能会带上颜色明显不同的边框；
///
///    - 在其他系统上可能完全没有效果。
///
///  * `title` *（默认启用）*
///
///    在被提醒界面的标题前加上响铃 emoji（🔔），直到终端重新聚焦或被交互（例如收到
///    键盘输入）为止。
///
///  * `border`
///
///    在被提醒界面周围显示边框，直到终端重新聚焦或被交互（例如收到键盘输入）为止。
///
///    在 GTK 上自 1.2.0 起可用，在 macOS 上自 1.2.1 起可用
///
/// 示例：`audio`、`no-audio`、`system`、`no-system`
///
/// 自 1.2.0 起可用。
@"bell-features": BellFeatures = .{},

/// 若已启用 `audio` 响铃特性，该项为音频文件的路径。若路径不是绝对路径，则相对于引用
/// 它的那份配置文件所在目录；若作为命令行标志使用，则相对于当前工作目录。路径可以用
/// `~/` 前缀引用用户主目录。
///
/// 在 GTK 上自 1.2.0 起可用，在 macOS 上自 1.3.0 起可用。
@"bell-audio-path": ?Path = null,

/// 若已启用 `audio` 响铃特性，该项为播放该音频文件的音量（相对于系统音量）。取值为
/// 0.0（静音）到 1.0（尽可能大声）之间的浮点数，默认值为 0.5。
///
/// 在 GTK 上自 1.2.0 起可用，在 macOS 上自 1.3.0 起可用。
@"bell-audio-volume": f64 = 0.5,

/// 控制 Ghostty 显示的应用内通知。
///
/// 在 Linux（GTK）上，应用内通知以浮层提示（toast）形式呈现，覆盖显示在终端窗口之上，
/// 用于展示并不关键但可能重要的信息。
///
/// 可能的通知有：
///
///   - `clipboard-copy`（默认：true）- 文本复制到剪贴板时显示通知。
///   - `config-reload`（默认：true）- 配置重新加载时显示通知。
///
/// 要启用某项通知，写出该通知的名称；要禁用某项通知，在名称前加 `no-` 前缀。例如要
/// 禁用 `clipboard-copy`，把该配置设为 `no-clipboard-copy`；要启用它，则设为
/// `clipboard-copy`。
///
/// 多项通知可用逗号分隔，一并启用或禁用。
///
/// 取值为 "false" 会禁用全部通知，取值为 "true" 会启用全部通知。
///
/// 该配置仅作用于 GTK。
///
/// 自 1.1.0 起可用。
@"app-notifications": AppNotifications = .{},

/// 只要不是 false，macOS 上的全屏模式就不使用原生全屏，而是不带动画地把窗口全屏并
/// 使用一个新的 Space。由于不使用动画，它比原生全屏模式更快。
///
/// 重要提示：该模式下标签页 **无法使用**。非原生全屏会移除标题栏，而 macOS 原生标签页
/// 需要标题栏。若要使用标签页，请勿使用该模式。
///
/// 若对带标签页的窗口执行全屏，当前聚焦的标签页会进入全屏，其余标签页则留在后台的
/// 另一个窗口中。可用 command+波浪号等常规窗口切换快捷键切到该窗口。退出全屏后，窗口
/// 会恢复到此前的标签页状态。
///
/// 允许的取值为：
///
///   * `true` - 使用非原生 macOS 全屏并隐藏菜单栏
///   * `false` - 使用原生 macOS 全屏
///   * `visible-menu` - 使用非原生 macOS 全屏并保持菜单栏可见
///   * `padded-notch` - 使用非原生 macOS 全屏并隐藏菜单栏，同时确保窗口不被带刘海
///     设备上的刘海遮挡。刘海周围的区域目前保持透明，将来可能会用窗口背景色填充。
///
/// 在运行时更改该选项有效，但只在窗口下一次进入全屏时生效。若窗口已处于全屏，会保留
/// 此前的设置，直到退出全屏为止。
@"macos-non-native-fullscreen": NonNativeFullscreen = .false,

/// macOS 标题栏中的窗口按钮是否可见。窗口按钮即多数 macOS 应用左上角那组彩色按钮，
/// 也称“红绿灯”，用于关闭、最小化和缩放窗口。
///
/// 当 `window-decoration = none` 或 `macos-titlebar-style = hidden` 时该设置无效，
/// 因为这些模式下窗口按钮始终隐藏。
///
/// 有效值为：
///
///   * `visible` - 显示窗口按钮。
///   * `hidden` - 隐藏窗口按钮。
///
/// 默认值为 `visible`。
///
/// 在运行时更改该选项只作用于新建窗口。
///
/// 自 1.2.0 起可用。
@"macos-window-buttons": MacWindowButtons = .visible,

/// macOS 标题栏的样式。可用取值为："native"、"transparent"、"tabs" 和 "hidden"。
///
/// "native" 样式使用完全未作定制的原生 macOS 标题栏，标题栏会与窗口主题保持一致
/// （参见 `window-theme`）。
///
/// "transparent" 样式与 "native" 相同，但标题栏透明，可透出窗口背景色。这样窗口外观
/// 更浑然一体，但相比典型的 macOS 应用略显另类，也未必适配所有主题。
///
/// "transparent" 样式还会实时跟随窗口背景色的动态变化，例如通过 OSC 11 修改背景色。
/// 为了观感更佳，这只在该终端是紧贴窗口顶部的窗口、标签页或分屏时才会发生，以免出现
/// 标题栏颜色变了而顶部所有终端却不匹配的割裂感。
///
/// "tabs" 样式是完全自定义的标题栏，把标签栏整合进标题栏。该标题栏始终与终端背景色
/// 保持一致。该样式有一些限制：在 macOS 13 及更早版本上，保存的窗口状态无法正确恢复
/// 标签页；macOS 14 没有该问题，其他 macOS 版本未经测试。
///
/// "hidden" 样式会隐藏标题栏。但与 `window-decoration = none` 不同，它不会移除窗口
/// 边框，也不会让窗口变成直角。在运行时切换到该选项或从该选项切走，可能对已有窗口
/// 产生异常影响。
///
/// 取 "hidden" 时，顶部标题栏区域不再可用于拖动窗口。此时可在窗口边框的可调整大小
/// 区域按住 option 并点按来拖动窗口。这是 macOS 的标准行为，并非 Ghostty 提供的功能。
///
/// 默认值为 "transparent"。这是一个主观取舍，但笔者认为它观感最佳，且适用于多数场景。
///
/// 在运行时更改该选项只作用于新建窗口。
@"macos-titlebar-style": MacTitlebarStyle = .transparent,

/// macOS 标题栏中的代理图标是否可见。代理图标即代表当前工作目录所在文件夹的那个图标，
/// 在 macOS 内置的 Terminal.app 标题栏中可以很清楚地看到。
///
/// 代理图标只在原生 macOS 标题栏样式下可见。
///
/// 有效值为：
///
///   * `visible` - 显示代理图标。
///   * `hidden` - 隐藏代理图标。
///
/// 默认值为 `visible`。
///
/// 该设置可在运行时更改，并作用于所有已打开的窗口，但要等到这些窗口的工作目录再次
/// 变化后才生效。因此改完该设置后，通常需要 `cd` 到其他目录、在编辑器中打开另一个
/// 文件等，才能看到效果。
@"macos-titlebar-proxy-icon": MacTitlebarProxyIcon = .visible,

/// 控制把文件或文件夹拖放到 macOS 程序坞中 Ghostty 图标上时的开窗行为。
///
/// 有效值为：
///
///   * `new-tab` - 在当前窗口中新建标签页；若没有窗口则新建窗口。
///   * `new-window` - 无条件新建窗口。
///
/// 默认值为 `new-tab`。
///
/// 该设置仅在 macOS 上受支持，在其他平台上无效。
@"macos-dock-drop-behavior": MacOSDockDropBehavior = .@"new-tab",

/// macOS 没有独立的 “alt” 键，取而代之的是行为略有不同的 “option” 键。在 macOS 上，
/// option 键加某个字符默认有时会产生一个 Unicode 字符，例如在美式标准布局下 option-b
/// 产生 “∫”。若希望在终端程序或 shell 的快捷键中把 “option” 当作 “alt” 使用，该行为
/// 可能并不理想。
///
/// 该配置可改变上述行为，使 option 被视为 alt。
///
/// 默认行为（未设置时）取决于当前的键盘布局。若键盘布局属于下列之一，则默认值为
/// "true"，否则默认值为 "false"。默认值为 "true" 的键盘布局有：
///
///   - 美式标准（U.S. Standard）
///   - 美式国际（U.S. International）
///
/// 注意，若某个 *Option* 序列不产生可打印字符，则无论该设置为何都会被视为 *Alt*
/// （例如 `alt+ctrl+a`）。
///
/// 可显式设置的取值：
///
/// 若为 `true`，*Option* 键会被视为 *Alt*。这样期望 *Alt* 的终端序列可正常工作，但
/// 若原本通过 *Alt* 键输入 Unicode 序列，该功能会失效。
///
/// 可设为 `false` 以恢复 macOS 的 *Alt* 键 Unicode 序列，但这会使期望 *Alt* 的终端
/// 序列失效。
///
/// 取值 `left` 或 `right` 分别只对左侧或右侧的 *Option* 键启用该行为。
@"macos-option-as-alt": ?inputpkg.OptionAsAlt = null,

/// 是否启用 macOS 窗口阴影。默认值为 true。在某些窗口管理器和窗口透明度设置下，设为
/// false 可能观感更佳。
@"macos-window-shadow": bool = true,

/// 若为 true，程序坞和应用切换器中的 macOS 图标会被隐藏。该配置主要面向以快速终端
/// 模式为主的使用者。
///
/// 注意，设为 true 意味着键盘布局变化将不再自动生效。
///
/// 该配置控制 macOS 应用是否被排除在程序坞和应用切换器之外，即处于“隐藏”状态。它主要
/// 面向以快速终端模式为主的使用者，但作为通用配置适用于任何场景。
///
/// 可用取值：
///
///   * `never` - macOS 应用从不隐藏。
///   * `always` - macOS 应用始终隐藏。
///
/// 注意：macOS 应用处于隐藏状态时，键盘布局变化将不再自动生效。这是 macOS 的限制。
///
/// 自 1.2.0 起可用。
@"macos-hidden": MacHidden = .never,

/// 若为 true，macOS 上的 Ghostty 在检测到正在显示密码提示时会自动启用“安全输入”功能。
///
/// “安全输入”是 macOS 的一项安全特性，可阻止应用读取键盘事件。始终可通过
/// `Ghostty > 安全键盘输入` 菜单项手动启用。
///
/// 注意，自动检测密码提示基于启发式判断，未必总能符合预期。具体来说，它在 SSH 连接
/// 中不起作用，也可能存在其他失效场景。
///
/// 禁用该特性的一个理由是：若发现它干扰了正当的辅助功能软件（或使用辅助功能 API 的
/// 软件），因为安全输入会阻止任何应用读取键盘事件。
@"macos-auto-secure-input": bool = true,

/// 若为 true，Ghostty 会在安全输入启用时显示图形提示。一般建议保留该提示，以便知晓
/// 安全输入何时处于启用状态。
///
/// 通常安全输入只在显示密码提示时才会激活，或由用户手动（且通常是临时地）启用。不过
/// 若一直开着安全输入，该提示可能造成干扰，此时可以将其禁用。
@"macos-secure-input-indication": bool = true,

/// 若为 true，Ghostty 在 macOS 上会暴露并处理内置的 AppleScript 字典。
///
/// 若为 false，所有 AppleScript 交互都会被禁用，包括 AppleScript 命令，以及对窗口、
/// 标签页和终端的 AppleScript 对象查找。
///
/// 默认值为 true。
@"macos-applescript": bool = true,

/// 自定义 macOS 应用图标。
///
/// 该配置只影响出现在程序坞、应用切换器等处的图标，不影响访达中的图标——后者由已签名
/// 应用包中的硬编码值控制，无法在运行时更改。关于具体影响范围，参见 Apple 关于
/// `NSApplication.icon` 的文档，Ghostty 正是通过该 API 设置图标的。
///
/// 有效值：
///
///  * `official` - 使用官方 Ghostty 图标。
///  * `blueprint`、`chalkboard`、`microchip`、`glass`、`holographic`、`paper`、
///    `retro`、`xray` - 由艺术家手工创作的官方 Ghostty 图标变体（非 AI 生成）。
///  * `custom` - 使用完全自定义的图标，其位置须通过额外的 `macos-custom-icon` 配置
///    指定。
///  * `custom-style` - 使用官方 Ghostty 图标，但对各图层应用自定义样式。自定义样式
///    须通过额外的 `macos-icon` 前缀配置指定。该样式要求同时设置
///    `macos-icon-ghost-color` 和 `macos-icon-screen-color`。
///
/// 警告：`custom-style` 选项尚属 _实验性_。自定义样式的格式将来可能变化，具体可用的
/// 图层与定制选项仍在敲定中。
///
/// 其他注意事项：
///
///   * 更新对话框中的图标始终是官方图标。这是因为更新对话框由另一套框架管理，定制它
///     需要相当大的工作量。
@"macos-icon": MacAppIcon = .official,

/// 自定义图标文件的绝对路径。
/// 支持的格式包括 PNG、JPEG 和 ICNS。
///
/// 默认为 `~/.config/ghostty/Ghostty.icns`
@"macos-custom-icon": ?[:0]const u8 = null,

/// macOS 应用图标外框所用的材质。
///
/// 有效值：
///
///  * `aluminum` - 拉丝铝外框。这是默认值。
///  * `beige` - 经典的 90 年代电脑米色外框。
///  * `plastic` - 有光泽的深色塑料外框。
///  * `chrome` - 亮面镀铬外框。
///
/// 注意：当 `macos-icon` 设为 `custom-style` 时，该配置为必填项。
@"macos-icon-frame": MacAppIconFrame = .aluminum,

/// macOS 应用图标中幽灵的颜色。
///
/// 注意：当 `macos-icon` 设为 `custom-style` 时，该配置为必填项。
///
/// 指定为十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。
@"macos-icon-ghost-color": ?Color = null,

/// macOS 应用图标中屏幕部分的颜色。
///
/// 屏幕采用线性渐变，因此可以指定构成该渐变的多个颜色。最多可用逗号分隔 64 个颜色，
/// 写作十六进制（`#RRGGBB` 或 `RRGGBB`）或 X11 具名颜色。第一个颜色位于渐变底部，
/// 最后一个颜色位于渐变顶部。
///
/// 注意：当 `macos-icon` 设为 `custom-style` 时，该配置为必填项。
@"macos-icon-screen-color": ?ColorList = null,

/// 是否允许 macOS “快捷指令”控制 Ghostty。
///
/// Ghostty 暴露了一系列动作，使“快捷指令”可以控制 Ghostty 并与之交互，包括新建终端、
/// 向终端发送文本、运行命令、调用任意快捷键动作等。
///
/// 这是一项强大的功能，但若恶意快捷指令得以安装并执行，则可能构成安全风险。因此该
/// 配置允许禁用该功能。
///
/// 有效值为：
///
/// * `ask` - 向用户询问权限。Ghostty 会记住该选择且不再询问，机制类似麦克风访问、
///   摄像头访问等其他 macOS 权限。
///
/// * `allow` - 允许“快捷指令”控制 Ghostty，不再询问。
///
/// * `deny` - 拒绝“快捷指令”控制 Ghostty。
///
/// 自 1.2.0 起可用。
@"macos-shortcuts": MacShortcuts = .ask,

/// 把每个界面（标签页、分屏、窗口）放入一个临时 `systemd` scope。
///
/// 这样可以按界面进行资源管理。例如某个 shell 程序占用内存过多时，OOM 监控只会终止
/// 该 shell，而不是整个 Ghostty 进程；同样，某个 shell 程序占用 CPU 过多时，只有该
/// 界面会被限速。
///
/// 这会使启动变慢（约一百毫秒），因此默认值为 "single-instance"。在单实例模式下只有
/// 一个 Ghostty 实例在运行（参见 gtk-single-instance），因此该启动开销只需承担一次。
/// 此外单实例的 Ghostty 更可能拥有大量窗口、标签页等，cgroup 隔离的收益也更大。
///
/// 该功能需要 `systemd`。若 `systemd` 不可用，cgroup 初始化会失败。默认情况下这不会
/// 妨碍 Ghostty 工作（参见 `linux-cgroup-hard-fail`）。
///
/// 更改该值并重新加载配置不会影响已有界面。
///
/// 有效值为：
///
///   * `never` - 从不使用 cgroups。
///   * `always` - 始终使用 cgroups。
///   * `single-instance` - 仅对以单实例应用方式启动的 Ghostty 实例启用 cgroups
///     （参见 gtk-single-instance）。
@"linux-cgroup": LinuxCgroup = if (builtin.os.tag == .linux)
    .@"single-instance"
else
    .never,

/// 单个终端进程（标签页、分屏、窗口等）的内存上限，以字节为单位。若未设置则不施加
/// 内存上限。
///
/// 注意该配置设置的是临时 `systemd` scope 上的 `MemoryHigh`，属于软限制。应另行配置
/// `systemd-oom` 之类的机制，以终止内存压力过高的进程。
///
/// 更改该值并重新加载配置不会影响已有界面。
///
/// 更多信息参见 `systemd.resource-control` 手册页：
/// https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html
@"linux-cgroup-memory-limit": ?u64 = null,

/// 单个终端进程（标签页、分屏、窗口等）的进程数上限。若未设置则不施加上限。
///
/// 注意该配置设置的是临时 `systemd` scope 上的 `TasksMax`，属于硬限制。
///
/// 更改该值并重新加载配置不会影响已有界面。
///
/// 更多信息参见 `systemd.resource-control` 手册页：
/// https://www.freedesktop.org/software/systemd/man/latest/systemd.resource-control.html
@"linux-cgroup-processes-limit": ?u64 = null,

/// 若为 false，则创建临时 `systemd` scope（用于 `linux-cgroup`）允许失败，且失败会被
/// 忽略。若把 cgroup 隔离视为“锦上添花”而非关键的资源管理特性，该取值很有用，因为
/// 即使 `systemd` API 调用失败，界面创建也不会失败。
///
/// 若为 true，则任何临时 `systemd` scope 创建失败都会导致界面创建失败。
///
/// 更改该值并重新加载配置不会影响已有界面。
@"linux-cgroup-hard-fail": bool = false,

/// 启用或禁用 GTK 的 OpenGL 调试日志。调试构建的默认值为 `true`，其他构建为 `false`。
///
/// 自 1.1.0 起可用。
@"gtk-opengl-debug": bool = builtin.mode == .Debug,

/// 若为 `true`，Ghostty GTK 应用以单实例模式运行：若已有进程在运行，则每次启动新的
/// `ghostty` 进程都会打开一个新窗口。
///
/// 若为 `false`，每个新的 ghostty 进程都会启动一个独立的应用。
///
/// 若为 `detect`，Ghostty 默认按 true（单实例）处理，但下列任一场景成立时除外：
///
/// 1. TERM_PROGRAM 环境变量为非空值。此时认为 Ghostty 是从图形终端会话中启动的，
/// 用户希望得到一个独立实例。
///
/// 2. 存在任何命令行参数。此时认为用户在传入自定义的 Ghostty 配置。单实例模式会沿用
/// 启动时的配置，因此必须禁用单实例才能加载新配置。
///
/// 若上述任一场景产生了误判，可显式把该配置设为所需的行为。
///
/// 1.2 之前的选项 `desktop` 已废弃，请改用 `detect`。
///
/// 默认值为 `detect`。
///
/// 注意，Ghostty 的调试构建使用独立的单实例 ID，因此可以在不与发布构建冲突的情况下
/// 测试单实例行为。
@"gtk-single-instance": GtkSingleInstance = .default,

/// 启用后会显示完整的 GTK 标题栏，而非窗口管理器的简易标题栏。该选项的具体表现因窗口
/// 管理器而异。
///
/// 当 `window-decoration` 为 none 时，或在 macOS 下运行时，该选项无效。
@"gtk-titlebar": bool = true,

/// 决定 GTK 标签栏吸附在屏幕的哪一侧。支持 top、bottom 和 hidden，默认值为 top。
///
/// 设为 `hidden` 时，标题栏中会出现一个显示标签页数量的按钮，可用它打开标签页总览以
/// 查看各标签页。此外，若窗口没有标题栏，可把 `toggle_tab_overview` 动作绑定到快捷键，
/// 也可以直接用快捷键切换标签页。
@"gtk-tabs-location": GtkTabsLocation = .top,

/// 若为 `true`，窗口最大化时隐藏标题栏，取消最大化时重新显示。仅限 GTK。
///
/// 自 1.1.0 起可用。
@"gtk-titlebar-hide-when-maximized": bool = false,

/// 决定顶部与底部标签栏的外观。
///
/// 有效值为：
///
///  * `flat` - 顶部与底部栏与终端窗口齐平。
///  * `raised` - 顶部与底部栏在终端区域上投下阴影。
///  * `raised-border` - 与 `raised` 类似，但阴影替换为更含蓄的边框。
@"gtk-toolbar-style": GtkToolbarStyle = .raised,

/// GTK 标题栏的样式。可用取值为 `native` 和 `tabs`。
///
/// `native` 标题栏样式是传统标题栏，含标题、若干按钮和窗口控件。若窗口中打开了多个
/// 标签页，标题栏下方会另外出现一条标签栏。
///
/// `tabs` 标题栏把标签栏与传统标题栏合二为一。使用多标签页时可节省屏幕纵向空间。
/// `tabs` 标题栏的一个限制是不能再通过标题拖动标题栏（因为它们现在是标签页标题），
/// 但可以用 `tabs` 标题栏的其他区域拖动窗口。
///
/// 默认样式为 `native`。
@"gtk-titlebar-style": GtkTitlebarStyle = .native,

/// 若为 `true`（默认值），Ghostty GTK 标签页会采用“宽”样式。宽标签页是新的典型
/// GNOME 风格，标签页会填满可用空间。若设为 `false`，标签页只占用所需空间，即旧样式。
@"gtk-wide-tabs": bool = true,

/// 若为 `true`（默认值），在触控板上双指水平滚动可切换标签页。向左滚动切到下一个标签
/// 页，向右滚动切到上一个标签页。设为 `false` 可禁用该行为。
///
/// 自 1.4.0 起可用。
@"gtk-horizontal-tab-scroll": bool = true,

/// 要加载的自定义 CSS 文件。
///
/// GTK CSS 文档见以下链接：
///
///   * https://docs.gtk.org/gtk4/css-overview.html - GTK CSS 概览。
///   * https://docs.gtk.org/gtk4/css-properties.html - 受支持 CSS 属性的完整列表。
///
/// 用 `env GTK_DEBUG=interactive ghostty` 启动 Ghostty，即可通过 GTK Inspector 实时
/// 调整 Ghostty 的 CSS。CSS 文件中的错误也会在启动 Ghostty 的那个终端里报告。关于
/// GTK Inspector 的更多信息，参见
/// https://developer.gnome.org/documentation/tools/inspector.html。
///
/// 该配置可重复多次以加载多个文件。在文件路径前加上 ? 字符，可在文件不存在时不报错。
/// 若要引入以字面量 ? 开头的文件，请把文件路径用双引号（"）括起来。
/// 单个样式表的文件大小上限为 5MiB。
///
/// 自 1.1.0 起可用。
@"gtk-custom-css": RepeatablePath = .{},

/// 若为 `true`（默认值），终端中运行的程序可通过 OSC 9 或 OSC 777 等转义序列显示桌面
/// 通知。
@"desktop-notifications": bool = true,

/// 若为 `true`（默认值），终端中运行的程序可通过 ConEmu 的 OSC 9;4 转义序列显示图形化
/// 进度条。若为 `false`，进度条序列会被静默忽略。
@"progress-style": bool = true,

/// 修改终端中粗体文本所用的颜色。
///
/// 该项可设为具体颜色，格式与 `background` 或 `foreground` 相同（例如 `#RRGGBB`，
/// 也支持其他格式，参见前述文档）。若设为具体颜色，则该颜色始终用作默认的粗体文本
/// 颜色，其余粗体颜色会被设为 `bright`。
///
/// 该项也可设为 `bright`，即对粗体文本使用高亮色调色板。例如文本为红色时，粗体会使用
/// 亮红色。终端调色板由 `palette` 设置，也可由终端程序自身通过 OSC 4 等转义序列覆盖。
/// （自 Ghostty 1.2.0 起，此前的配置 `bold-is-bright` 已废弃，由该用法取代。）
///
/// 自 Ghostty 1.2.0 起可用。
@"bold-color": ?BoldColor = null,

/// 弱化（faint）文本的不透明度（透明度的反面）。取值为 1 表示完全不透明，取值为 0
/// 表示完全透明。小于 0 或大于 1 的取值会被钳制到最接近的有效值。
///
/// 自 Ghostty 1.2.0 起可用。
@"faint-opacity": f64 = 0.5,

/// 该值将用于设置 `TERM` 环境变量。
/// 取巧之处：之所以带 `xterm` 前缀，是因为 vim 据此启用按键协议（具体来说会启用
/// `modifyOtherKeys`）及其他特性。vim 中存在一个用于修改该行为的选项：
/// `:set keyprotocol=ghostty:kitty`，但其实现中的一个缺陷导致该选项无法正常工作。
/// https://github.com/vim/vim/pull/13211 修复了该问题。
term: []const u8 = "xterm-ghostty",

/// 收到所运行命令发来的 `ENQ`（`0x05`）时要回送的字符串。若未设置，默认为空字符串。
@"enquiry-response": []const u8 = "",

/// 配置用于异步 IO、事件处理等的底层 API。
///
/// 多数用户应保持 `auto`。该取值会自动识别某些 API 不可用的场景（例如某些加固内核上
/// 的 `io_uring`）并回退到其他 API。不过若出于任何原因需要强制指定某个后端，可在此
/// 设置。
///
/// 根据多项基准测试，各后端在内存、CPU 和延迟方面没有统计学上的显著差异。后端的选择
/// 更多关乎兼容性与特性。
///
/// 可用选项：
///
///   * `auto` - 根据可用选项自动为该平台选择最佳后端。
///   * `epoll` - 使用 `epoll` API
///   * `io_uring` - 使用 `io_uring` API
///
/// 若所选后端在该平台上不可用，Ghostty 会回退到一个自动选定的可用后端。
///
/// 更改该值需要完全重启应用才能生效。
///
/// 该配置仅在 Linux 上受支持，因为只有该平台存在多种选择。在 macOS 上始终使用
/// `kqueue`。
///
/// 自 1.2.0 起可用。
@"async-backend": AsyncBackend = .auto,

/// 控制 Ghostty 的自动更新功能。目前仅在 macOS 上受支持，因为 Linux 构建通过并非由
/// Ghostty 集中管控的包管理器分发。
///
/// 检查或下载更新时，除底层协议本身要求的标准网络信息外，不会向本项目发送任何信息。
/// 换句话说：Ghostty 没有在更新流程中额外加入任何追踪。更新流程的做法是下载最新版本
/// 的信息，并在客户端与当前版本比对。
///
/// 有效值为：
///
///  * `off` - 禁用自动更新。
///  * `check` - 检查更新并在有可用更新时通知用户，但不自动下载或安装更新。
///  * `download` - 检查更新、自动下载更新并通知用户，但不自动安装更新。
///
/// 若未设置，则沿用 Sparkle 的默认行为，即遵循标准用户默认设置（`defaults(1)`）中
/// 保存的偏好。
///
/// 在运行时更改该值会在短暂延迟后生效。
@"auto-update": ?AutoUpdate = null,

/// 自动更新所使用的发布通道。
///
/// 该项的默认值与当前运行的 Ghostty 版本所属的发布通道一致。若下载的是 Ghostty 的
/// 预发布版本，该项会被设为 `tip`，从而接收预发布更新；若下载的是稳定版本，该项会被
/// 设为 `stable`，从而接收稳定版更新。
///
/// 有效值为：
///
///  * `stable` - 打了标签的稳定发布版本，例如 "1.0.0"。
///  * `tip` - 由主分支每次提交生成的预发布版本。数千人参与的私有 Beta 测试期间用的
///    正是该版本。它总体上稳定，但缺陷很可能多于稳定通道。
///
/// 更改该配置需要完全重启 Ghostty 才能生效。
///
/// 该配置仅在 macOS 上有效，因为只有 macOS 具备自动更新功能。
@"auto-update-channel": ?build_config.ReleaseChannel = null,

/// This is set by the CLI parser for deinit.
_arena: ?ArenaAllocator = null,

/// List of diagnostics that were generated during the loading of
/// the configuration.
_diagnostics: cli.DiagnosticList = .{},

/// The conditional truths for the configuration. This is used to
/// determine if a conditional configuration matches or not.
_conditional_state: conditional.State = .{},

/// The conditional keys that are used at any point during the configuration
/// loading. This is used to speed up the conditional evaluation process.
_conditional_set: std.EnumSet(conditional.Key) = .{},

/// The steps we can use to reload the configuration after it has been loaded
/// without reopening the files. This is used in very specific cases such
/// as loadTheme which has more details on why.
_replay_steps: std.ArrayList(Replay.Step) = .empty,

/// Set to true if Ghostty was executed as xdg-terminal-exec on Linux.
@"_xdg-terminal-exec": bool = false,

pub fn deinit(self: *Config) void {
    if (self._arena) |arena| arena.deinit();
    self.* = undefined;
}

/// Load the configuration according to the default rules:
///
///   1. Defaults
///   2. XDG config dir
///   3. "Application Support" directory (macOS only)
///   4. CLI flags
///   5. Recursively defined configuration files
///
pub fn load(alloc_gpa: Allocator) !Config {
    var result = try default(alloc_gpa);
    errdefer result.deinit();

    // If we have a configuration file in our home directory, parse that first.
    try result.loadDefaultFiles(alloc_gpa);

    // Parse the config from the CLI args.
    try result.loadCliArgs(alloc_gpa);

    // Parse the config files that were added from our file and CLI args.
    try result.loadRecursiveFiles(alloc_gpa);
    try result.finalize();

    return result;
}

pub fn default(alloc_gpa: Allocator) Allocator.Error!Config {
    // Build up our basic config
    var result: Config = .{
        ._arena = .init(alloc_gpa),
    };
    errdefer result.deinit();
    const alloc = result._arena.?.allocator();

    // Add our default keybindings
    try result.keybind.init(alloc);

    // Add our default command palette entries
    try result.@"command-palette-entry".init(alloc);

    // Add our default link for URL detection
    try result.link.links.append(alloc, .{
        .regex = url.regex,
        .action = .{ .open = {} },
        .highlight = .{ .hover_mods = inputpkg.ctrlOrSuper(.{}) },
    });

    return result;
}

/// Load configuration from an iterator that yields values that look like
/// command-line arguments, i.e. `--key=value`.
pub fn loadIter(
    self: *Config,
    alloc: Allocator,
    iter: anytype,
) !void {
    try cli.args.parse(Config, alloc, self, iter);
}

/// Load configuration from the target config file at `path`.
///
/// `path` must be resolved and absolute.
pub fn loadFile(self: *Config, alloc: Allocator, path: []const u8) !void {
    assert(std.fs.path.isAbsolute(path));
    var file = file_load.open(global.io(), path) catch |err| switch (err) {
        error.NotAFile => {
            log.warn(
                "config-file {s}: not reading because it is not a file",
                .{path},
            );
            return;
        },

        else => return err,
    };
    defer file.close(global.io());

    try self.loadFsFile(alloc, &file, path);
}

/// Load config from the given File.
fn loadFsFile(self: *Config, alloc: Allocator, file: *std.Io.File, path: []const u8) !void {
    std.log.info("reading configuration file path={s}", .{path});
    var buf: [2048]u8 = undefined;
    var file_reader = file.reader(global.io(), &buf);
    const reader = &file_reader.interface;
    try self.loadReader(alloc, reader, path);
}

/// Load config from the given Reader.
fn loadReader(self: *Config, alloc: Allocator, reader: *std.Io.Reader, path: []const u8) !void {
    bom: {
        // If the file starts with a UTF-8 byte order mark, skip it.
        // https://en.wikipedia.org/wiki/Byte_order_mark#UTF-8
        const bom: []const u8 = &.{ 0xef, 0xbb, 0xbf };
        const str = reader.peek(bom.len) catch break :bom;
        if (std.mem.eql(u8, str, bom)) {
            log.info("skipping UTF-8 byte order mark", .{});
            reader.toss(bom.len);
        }
    }
    var iter: cli.args.LineIterator = .{ .r = reader, .filepath = path };
    try self.loadIter(alloc, &iter);
    try self.expandPaths(std.fs.path.dirname(path).?);
}

test "handle bom in config files" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        const data = "\xef\xbb\xbfabnormal-command-exit-runtime = 2500\n";
        var reader: std.Io.Reader = .fixed(data);
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        try cfg.loadReader(
            alloc,
            &reader,
            "/home/ghostty/.config/ghostty/config.ghostty",
        );
        try cfg.finalize();

        try testing.expect(cfg._diagnostics.empty());
        try testing.expectEqual(
            2500,
            cfg.@"abnormal-command-exit-runtime",
        );
    }

    {
        const data = "abnormal-command-exit-runtime = 2500\n";
        var reader: std.Io.Reader = .fixed(data);
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        try cfg.loadReader(
            alloc,
            &reader,
            "/home/ghostty/.config/ghostty/config.ghostty",
        );
        try cfg.finalize();

        try testing.expect(cfg._diagnostics.empty());
        try testing.expectEqual(
            2500,
            cfg.@"abnormal-command-exit-runtime",
        );
    }
}

pub const OptionalFileAction = enum { loaded, not_found, @"error" };

/// Load optional configuration file from `path`. All errors are ignored.
///
/// Returns the action that was taken.
pub fn loadOptionalFile(
    self: *Config,
    alloc: Allocator,
    path: []const u8,
) OptionalFileAction {
    if (self.loadFile(alloc, path)) {
        return .loaded;
    } else |err| switch (err) {
        error.FileNotFound => return .not_found,
        else => {
            std.log.warn(
                "error reading optional config file, not loading err={} path={s}",
                .{ err, path },
            );

            return .@"error";
        },
    }
}

fn writeConfigTemplate(path: []const u8) !void {
    log.info("creating template config file: path={s}", .{path});
    if (std.fs.path.dirname(path)) |dir_path| {
        try std.Io.Dir.cwd().createDirPath(global.io(), dir_path);
    }
    const file = try std.Io.Dir.createFileAbsolute(global.io(), path, .{});
    defer file.close(global.io());
    var buf: [4096]u8 = undefined;
    var file_writer = file.writer(global.io(), &buf);
    const writer = &file_writer.interface;
    try writer.print(
        @embedFile("./config-template"),
        .{ .path = path },
    );
    try writer.flush();
}

/// Load configurations from the default configuration files. The default
/// configuration file is at `$XDG_CONFIG_HOME/ghostty/config.ghostty`.
///
/// On macOS, `$HOME/Library/Application Support/$CFBundleIdentifier/`
/// is also loaded.
///
/// The legacy `config` file (without extension) is first loaded,
/// then `config.ghostty`.
pub fn loadDefaultFiles(self: *Config, alloc: Allocator) !void {
    // Load XDG first
    const legacy_xdg_path = try file_load.legacyDefaultXdgPath(alloc);
    defer alloc.free(legacy_xdg_path);
    const xdg_path = try file_load.defaultXdgPath(alloc);
    defer alloc.free(xdg_path);
    const xdg_loaded: bool = xdg_loaded: {
        const legacy_xdg_action = self.loadOptionalFile(alloc, legacy_xdg_path);
        const xdg_action = self.loadOptionalFile(alloc, xdg_path);
        if (xdg_action != .not_found and legacy_xdg_action != .not_found) {
            log.warn("both config files `{s}` and `{s}` exist.", .{ legacy_xdg_path, xdg_path });
            log.warn("loading them both in that order", .{});
            break :xdg_loaded true;
        }

        break :xdg_loaded xdg_action != .not_found or
            legacy_xdg_action != .not_found;
    };

    // On macOS load the app support directory as well
    if (comptime builtin.os.tag == .macos) {
        const legacy_app_support_path = try file_load.legacyDefaultAppSupportPath(alloc);
        defer alloc.free(legacy_app_support_path);
        const app_support_path = try file_load.preferredAppSupportPath(alloc);
        defer alloc.free(app_support_path);
        const app_support_loaded: bool = loaded: {
            const legacy_app_support_action = self.loadOptionalFile(
                alloc,
                legacy_app_support_path,
            );

            // The app support path and legacy may be the same, since we
            // use the `preferred` call above. If its the same, avoid
            // a double-load.
            const app_support_action: OptionalFileAction = if (!std.mem.eql(
                u8,
                legacy_app_support_path,
                app_support_path,
            )) self.loadOptionalFile(
                alloc,
                app_support_path,
            ) else .not_found;

            if (app_support_action != .not_found and legacy_app_support_action != .not_found) {
                log.warn(
                    "both config files `{s}` and `{s}` exist.",
                    .{ legacy_app_support_path, app_support_path },
                );
                log.warn("loading them both in that order", .{});
                break :loaded true;
            }

            break :loaded app_support_action != .not_found or
                legacy_app_support_action != .not_found;
        };

        // If both files are not found, then we create a template file.
        // For macOS, we only create the template file in the app support
        if (!app_support_loaded and !xdg_loaded) {
            writeConfigTemplate(app_support_path) catch |err| {
                log.warn("error creating template config file err={}", .{err});
            };
        }
    } else {
        if (!xdg_loaded) {
            writeConfigTemplate(xdg_path) catch |err| {
                log.warn("error creating template config file err={}", .{err});
            };
        }
    }
}

/// Load and parse the CLI args.
pub fn loadCliArgs(self: *Config, alloc_gpa: Allocator) !void {
    switch (builtin.os.tag) {
        .windows => {},

        // Fast-path if we are Linux/BSD and have no args.
        .linux, .freebsd => if (global.args().vector.len <= 1) return,

        // Everything else we have to at least try because it may
        // not use std.os.argv.
        else => {},
    }

    // On Linux, we have a special case where if the executing
    // program is "xdg-terminal-exec" then we treat all CLI
    // args as if they are a command to execute.
    //
    // In this mode, we also behave slightly differently:
    //
    //   - The initial window title is set to the full command. This
    //     can be used with window managers to modify positioning,
    //     styling, etc. based on the command.
    //
    // See: https://github.com/Vladimir-csp/xdg-terminal-exec
    if ((comptime builtin.os.tag == .linux) or (comptime builtin.os.tag == .freebsd)) {
        if (internal_os.xdg.parseTerminalExec(global.args().vector)) |args| {
            const arena_alloc = self._arena.?.allocator();

            // First, we add an artificial "-e" so that if we
            // replay the inputs to rebuild the config (i.e. if
            // a theme is set) then we will get the same behavior.
            try self._replay_steps.append(arena_alloc, .@"-e");

            // Next, take all remaining args and use that to build up
            // a command to execute.
            var builder: std.ArrayList([:0]const u8) = .empty;
            errdefer builder.deinit(arena_alloc);
            for (args) |arg_raw| {
                const arg = std.mem.sliceTo(arg_raw, 0);
                const copy = try arena_alloc.dupeZ(u8, arg);
                try self._replay_steps.append(arena_alloc, .{ .arg = copy });
                try builder.append(arena_alloc, copy);
            }

            self.@"_xdg-terminal-exec" = true;
            self.@"initial-command" = .{ .direct = try builder.toOwnedSlice(arena_alloc) };
            return;
        }
    }

    // We set config-default-files to true here because this
    // should always be reset so we can detect if it is set
    // in the CLI since it is documented as having no affect
    // from files.
    self.@"config-default-files" = true;

    // Keep track of the replay steps up to this point so we
    // can replay if we are discarding the default files.
    const replay_len_start = self._replay_steps.items.len;

    // font-family settings set via the CLI overwrite any prior values
    // rather than append. This avoids a UX oddity where you have to
    // specify `font-family=""` to clear the font families.
    const fields = &[_][]const u8{
        "font-family",
        "font-family-bold",
        "font-family-italic",
        "font-family-bold-italic",
    };
    inline for (fields) |field| @field(self, field).overwrite_next = true;
    defer {
        inline for (fields) |field| @field(self, field).overwrite_next = false;
    }

    // Initialize our CLI iterator.
    var iter = try cli.args.argsIterator(alloc_gpa, global.args());
    defer iter.deinit();
    try self.loadIter(alloc_gpa, &iter);

    // If we are not loading the default files, then we need to
    // replay the steps up to this point so that we can rebuild
    // the config without it.
    if (!self.@"config-default-files") reload: {
        const replay_len_end = self._replay_steps.items.len;
        if (replay_len_end == replay_len_start) break :reload;
        log.info("config-default-files unset, discarding configuration from default files", .{});

        var new_config = try self.cloneEmpty(alloc_gpa);
        errdefer new_config.deinit();
        var it = Replay.iterator(
            self._replay_steps.items[replay_len_start..replay_len_end],
            &new_config,
        );
        try new_config.loadIter(alloc_gpa, &it);
        self.deinit();
        self.* = new_config;
    }

    // Any paths referenced from the CLI are relative to the current working
    // directory.
    var buf: [std.fs.max_path_bytes]u8 = undefined;
    try self.expandPaths(buf[0..try std.Io.Dir.cwd().realPathFile(
        global.io(),
        ".",
        &buf,
    )]);
}

/// Load and parse the config files that were added in the "config-file" key.
pub fn loadRecursiveFiles(self: *Config, alloc_gpa: Allocator) !void {
    if (self.@"config-file".value.items.len == 0) return;
    const arena_alloc = self._arena.?.allocator();

    // Keeps track of loaded files to prevent cycles.
    var loaded = std.StringHashMap(void).init(alloc_gpa);
    defer loaded.deinit();

    // We need to insert all of our loaded config-file values
    // PRIOR to the "-e" in our replay steps, since everything
    // after "-e" becomes an "initial-command". To do this, we
    // dupe the values if we find it.
    var replay_suffix: std.ArrayList(Replay.Step) = .empty;
    defer replay_suffix.deinit(alloc_gpa);
    for (self._replay_steps.items, 0..) |step, i| if (step == .@"-e") {
        // We don't need to clone the steps because they should
        // all be allocated in our arena and we're keeping our
        // arena.
        try replay_suffix.appendSlice(alloc_gpa, self._replay_steps.items[i..]);

        // Remove our old values. Again, don't need to free any
        // memory here because its all part of our arena.
        self._replay_steps.shrinkRetainingCapacity(i);
        break;
    };

    // We must use a while below and not a for(items) because we
    // may add items to the list while iterating for recursive
    // config-file entries.
    var i: usize = 0;
    while (i < self.@"config-file".value.items.len) : (i += 1) {
        const path, const optional = switch (self.@"config-file".value.items[i]) {
            .optional => |path| .{ path, true },
            .required => |path| .{ path, false },
        };

        // Error paths
        if (path.len == 0) continue;

        // All paths should already be absolute at this point because
        // they're fixed up after each load.
        assert(std.fs.path.isAbsolute(path));

        // We must only load a unique file once
        if (try loaded.fetchPut(path, {}) != null) {
            const diag: cli.Diagnostic = .{
                .message = try std.fmt.allocPrintSentinel(
                    arena_alloc,
                    "config-file {s}: cycle detected",
                    .{path},
                    0,
                ),
            };

            try self._diagnostics.append(arena_alloc, diag);
            try self._replay_steps.append(arena_alloc, .{ .diagnostic = diag });
            continue;
        }

        var file = std.Io.Dir.openFileAbsolute(global.io(), path, .{}) catch |err| {
            if (err != error.FileNotFound or !optional) {
                const diag: cli.Diagnostic = .{
                    .message = try std.fmt.allocPrintSentinel(
                        arena_alloc,
                        "error opening config-file {s}: {}",
                        .{ path, err },
                        0,
                    ),
                };

                try self._diagnostics.append(arena_alloc, diag);
                try self._replay_steps.append(arena_alloc, .{ .diagnostic = diag });
            }
            continue;
        };
        defer file.close(global.io());

        const stat = try file.stat(global.io());
        switch (stat.kind) {
            .file => {},
            else => |kind| {
                const diag: cli.Diagnostic = .{
                    .message = try std.fmt.allocPrintSentinel(
                        arena_alloc,
                        "config-file {s}: not reading because file type is {s}",
                        .{ path, @tagName(kind) },
                        0,
                    ),
                };

                try self._diagnostics.append(arena_alloc, diag);
                try self._replay_steps.append(arena_alloc, .{ .diagnostic = diag });
                continue;
            },
        }

        try self.loadFsFile(arena_alloc, &file, path);
    }

    // If we have a suffix, add that back.
    if (replay_suffix.items.len > 0) {
        try self._replay_steps.appendSlice(
            arena_alloc,
            replay_suffix.items,
        );
    }
}

/// Get the arena allocator associated with the configuration.
pub fn arenaAlloc(self: *Config) Allocator {
    return self._arena.?.allocator();
}

/// Change the state of conditionals and reload the configuration
/// based on the new state. This returns a new configuration based
/// on the new state. The caller must free the old configuration if they
/// wish.
///
/// This returns null if the conditional state would result in no changes
/// to the configuration. In this case, the caller can continue to use
/// the existing configuration or clone if they want a copy.
///
/// This doesn't re-read any files, it just re-applies the same
/// configuration with the new conditional state. Importantly, this means
/// that if you change the conditional state and the user in the interim
/// deleted a file that was referenced in the configuration, then the
/// configuration can still be reloaded.
pub fn changeConditionalState(
    self: *const Config,
    new: conditional.State,
) !?Config {
    // If the conditional state between the old and new is the same,
    // then we don't need to do anything.
    relevant: {
        inline for (@typeInfo(conditional.Key).@"enum".fields) |field| {
            const key: conditional.Key = @field(conditional.Key, field.name);

            // Conditional set contains the keys that this config uses. So we
            // only continue if we use this key.
            if (self._conditional_set.contains(key) and !deepEqual(
                @TypeOf(@field(self._conditional_state, field.name)),
                @field(self._conditional_state, field.name),
                @field(new, field.name),
            )) {
                break :relevant;
            }
        }

        // If we got here, then we didn't find any differences between
        // the old and new conditional state that would affect the
        // configuration.
        return null;
    }

    // Create our new configuration
    const alloc_gpa = self._arena.?.child_allocator;
    var new_config = try self.cloneEmpty(alloc_gpa);
    errdefer new_config.deinit();

    // Set our conditional state so the replay below can use it
    new_config._conditional_state = new;

    // Replay all of our steps to rebuild the configuration
    var it = Replay.iterator(self._replay_steps.items, &new_config);
    try new_config.loadIter(alloc_gpa, &it);
    try new_config.finalize();

    return new_config;
}

/// Expand the relative paths in config-files to be absolute paths
/// relative to the base directory.
fn expandPaths(self: *Config, base: []const u8) !void {
    const arena_alloc = self._arena.?.allocator();

    // Keep track of this step for replays
    try self._replay_steps.append(
        arena_alloc,
        .{ .expand = try arena_alloc.dupe(u8, base) },
    );

    // Expand all of our paths
    inline for (@typeInfo(Config).@"struct".fields) |field| {
        switch (field.type) {
            RepeatablePath, Path => {
                try @field(self, field.name).expand(
                    arena_alloc,
                    base,
                    &self._diagnostics,
                );
            },
            ?RepeatablePath, ?Path => {
                if (@field(self, field.name)) |*path| {
                    try path.expand(
                        arena_alloc,
                        base,
                        &self._diagnostics,
                    );
                }
            },
            else => {},
        }
    }
}

fn loadTheme(self: *Config, theme: Theme) !void {
    // Load the correct theme depending on the conditional state.
    // Dark/light themes were programmed prior to conditional configuration
    // so when we introduce that we probably want to replace this.
    const name: []const u8 = switch (self._conditional_state.theme) {
        .light => theme.light,
        .dark => theme.dark,
    };

    // Find our theme file and open it. See the open function for details.
    const themefile = (try themepkg.open(
        self._arena.?.allocator(),
        name,
        &self._diagnostics,
    )) orelse return;
    const path = themefile.path;
    const file = themefile.file;
    defer file.close(global.io());

    // From this point onwards, we load the theme and do a bit of a dance
    // to achieve two separate goals:
    //
    //   (1) We want the theme to be loaded and our existing config to
    //       override the theme. So we need to load the theme and apply
    //       our config on top of it.
    //
    //   (2) We want to free existing memory that we aren't using anymore
    //       as a result of reloading the configuration.
    //
    // Point 2 is strictly a result of aur approach to point 1, but it is
    // a nice property to have to limit memory bloat as much as possible.

    // Load into a new configuration so that we can free the existing memory.
    const alloc_gpa = self._arena.?.child_allocator;
    var new_config = try self.cloneEmpty(alloc_gpa);
    errdefer new_config.deinit();

    // Load our theme
    var buf: [2048]u8 = undefined;
    var file_reader = file.reader(global.io(), &buf);
    const reader = &file_reader.interface;
    var iter: cli.args.LineIterator = .{ .r = reader, .filepath = path };
    try new_config.loadIter(alloc_gpa, &iter);

    // Setup our replay to be conditional.
    conditional: for (new_config._replay_steps.items) |*item| {
        switch (item.*) {
            .expand, .diagnostic => {},

            // If we see "-e" then we do NOT make the following arguments
            // conditional since they are supposed to be part of the
            // initial command.
            .@"-e" => break :conditional,

            // Change our arg to be conditional on our theme.
            .arg => |v| {
                const alloc_arena = new_config._arena.?.allocator();
                const conds = try alloc_arena.alloc(Conditional, 1);
                conds[0] = .{
                    .key = .theme,
                    .op = .eq,
                    .value = @tagName(self._conditional_state.theme),
                };
                item.* = .{ .conditional_arg = .{
                    .conditions = conds,
                    .arg = v,
                } };
            },

            .conditional_arg => |v| {
                const alloc_arena = new_config._arena.?.allocator();
                const conds = try alloc_arena.alloc(Conditional, v.conditions.len + 1);
                conds[0] = .{
                    .key = .theme,
                    .op = .eq,
                    .value = @tagName(self._conditional_state.theme),
                };
                @memcpy(conds[1..], v.conditions);
                item.* = .{ .conditional_arg = .{
                    .conditions = conds,
                    .arg = v.arg,
                } };
            },
        }
    }

    // Replay our previous inputs so that we can override values
    // from the theme.
    var slice_it = Replay.iterator(self._replay_steps.items, &new_config);
    try new_config.loadIter(alloc_gpa, &slice_it);

    // Success, swap our new config in and free the old.
    self.deinit();
    self.* = new_config;
}

/// Call this once after you are done setting configuration. This
/// is idempotent but will waste memory if called multiple times.
pub fn finalize(self: *Config) !void {
    // We always load the theme first because it may set other fields
    // in our config.
    if (self.theme) |theme| {
        const different = !std.mem.eql(u8, theme.light, theme.dark);

        // Warning: loadTheme will deinit our existing config and replace
        // it so all memory from self prior to this point will be freed.
        try self.loadTheme(theme);

        // If we have different light vs dark mode themes, disable
        // window-theme = auto since that breaks it.
        if (different) {
            // This setting doesn't make sense with different light/dark themes
            // because it'll force the theme based on the Ghostty theme.
            if (self.@"window-theme" == .auto) self.@"window-theme" = .system;

            // Mark that we use a conditional theme
            self._conditional_set.insert(.theme);
        }
    }

    const alloc = self._arena.?.allocator();

    // Used for a variety of defaults. See the function docs as well the
    // specific variable use sites for more details.
    const probable_cli = probableCliEnvironment();

    // If we have a font-family set and don't set the others, default
    // the others to the font family. This way, if someone does
    // --font-family=foo, then we try to get the stylized versions of
    // "foo" as well.
    if (self.@"font-family".count() > 0) {
        const fields = &[_][]const u8{
            "font-family-bold",
            "font-family-italic",
            "font-family-bold-italic",
        };
        inline for (fields) |field| {
            if (@field(self, field).count() == 0) {
                @field(self, field) = try self.@"font-family".clone(alloc);
            }
        }
    }

    // Prevent setting TERM to an empty string
    if (self.term.len == 0) {
        // HACK: See comment above at definition
        self.term = "xterm-ghostty";
    }

    // The default for the working directory depends on the system.
    var wd: WorkingDirectory = self.@"working-directory" orelse if (probable_cli)
        .inherit
    else
        .home;

    // If we are missing either a command or home directory, we need
    // to look up defaults which is kind of expensive. We only do this
    // on desktop.
    if ((comptime !builtin.target.cpu.arch.isWasm()) and
        (comptime !builtin.is_test))
    {
        if (self.command == null or wd == .home) command: {
            // First look up the command using the SHELL env var if needed.
            // We don't do this in flatpak because SHELL in Flatpak is always
            // set to /bin/sh.
            if (self.command) |cmd|
                log.info("shell src=config value={}", .{cmd})
            else shell_env: {
                // Flatpak always gets its shell from outside the sandbox
                if (internal_os.isFlatpak()) break :shell_env;

                // If we were launched from the desktop, our SHELL env var
                // will represent our SHELL at login time. We only want to
                // read from SHELL if we're in a probable CLI environment.
                if (!probable_cli) break :shell_env;

                const value = global.environ().getAlloc(alloc, "SHELL") catch |err| switch (err) {
                    error.EnvironmentVariableMissing => break :shell_env,
                    else => return err,
                };
                defer alloc.free(value);

                log.info("default shell source=env value={s}", .{value});

                const copy = try alloc.dupeZ(u8, value);
                self.command = .{ .shell = copy };

                // If we don't need the working directory, then we can exit now.
                if (wd != .home) break :command;
            }

            switch (builtin.os.tag) {
                .windows => {
                    if (self.command == null) {
                        log.warn("no default shell found, will default to using cmd", .{});
                        self.command = .{ .shell = "cmd.exe" };
                    }

                    if (wd == .home) {
                        var environ_map = try global.environMap();
                        defer environ_map.deinit();
                        var buf: [std.fs.max_path_bytes]u8 = undefined;
                        if (try internal_os.home(global.io(), &environ_map, &buf)) |home| {
                            wd = .{ .path = try alloc.dupe(u8, home) };
                        } else {
                            wd = .inherit;
                        }
                    }
                },

                else => {
                    // We need the passwd entry for the remainder
                    const pw = try internal_os.passwd.get(alloc);
                    if (self.command == null) {
                        if (pw.shell) |sh| {
                            log.info("default shell src=passwd value={s}", .{sh});
                            self.command = .{ .shell = sh };
                        }
                    }

                    if (wd == .home) {
                        if (pw.home) |home| {
                            log.info("default working directory src=passwd value={s}", .{home});
                            wd = .{ .path = home };
                        } else {
                            wd = .inherit;
                        }
                    }

                    if (self.command == null) {
                        log.warn("no default shell found, will default to using sh", .{});
                    }
                },
            }
        }
    }
    try wd.finalize(alloc);
    self.@"working-directory" = wd;

    // Apprt-specific defaults
    switch (build_config.app_runtime) {
        .none => {},
        .gtk => {
            switch (self.@"gtk-single-instance") {
                .true, .false => {},

                // For detection, we assume single instance unless we're
                // in a CLI environment, then we disable single instance.
                .detect => self.@"gtk-single-instance" = if (probable_cli)
                    .false
                else
                    .true,
            }
        },
    }

    // Default our click interval
    if (self.@"click-repeat-interval" == 0 and
        (comptime !builtin.is_test))
    {
        self.@"click-repeat-interval" = internal_os.clickInterval() orelse 500;
    }

    // Clamp our mouse scroll multiplier
    self.@"mouse-scroll-multiplier".precision = @min(10_000.0, @max(0.01, self.@"mouse-scroll-multiplier".precision));
    self.@"mouse-scroll-multiplier".discrete = @min(10_000.0, @max(0.01, self.@"mouse-scroll-multiplier".discrete));

    // Clamp our split opacity
    self.@"unfocused-split-opacity" = @min(1.0, @max(0.15, self.@"unfocused-split-opacity"));

    // Clamp our contrast
    self.@"minimum-contrast" = @min(21, @max(1, self.@"minimum-contrast"));

    // Minimum window size
    if (self.@"window-width" > 0) self.@"window-width" = @max(10, self.@"window-width");
    if (self.@"window-height" > 0) self.@"window-height" = @max(4, self.@"window-height");

    // If URLs are disabled, cut off the first link. The first link is
    // always the URL matcher.
    if (!self.@"link-url") self.link.links.items = self.link.links.items[1..];

    // We warn when the quit-after-last-window-closed-delay is set to a very
    // short value because it can cause Ghostty to quit before the first
    // window is even shown.
    if (self.@"quit-after-last-window-closed-delay") |duration| {
        if (duration.duration < 5 * std.time.ns_per_s) {
            log.warn(
                "quit-after-last-window-closed-delay is set to a very short value ({f}), which might cause problems",
                .{duration},
            );
        }
    }

    // We can't set this as a struct default because our config is
    // loaded in environments where a build config isn't available.
    if (self.@"auto-update-channel" == null) {
        self.@"auto-update-channel" = build_config.release_channel;
    }

    self.@"faint-opacity" = std.math.clamp(self.@"faint-opacity", 0.0, 1.0);

    // Finalize key remapping set for efficient lookups
    self.@"key-remap".finalize();
}

/// Callback for src/cli/args.zig to allow us to handle special cases
/// like `--help` or `-e`. Returns "false" if the CLI parsing should halt.
pub fn parseManuallyHook(
    self: *Config,
    alloc: Allocator,
    arg: []const u8,
    iter: anytype,
) !bool {
    if (std.mem.eql(u8, arg, "-e")) {
        // Add the special -e marker. This prevents:
        // (1) config-file from adding args to the end (see #2908)
        // (2) dark/light theme from making this conditional
        try self._replay_steps.append(alloc, .@"-e");

        // Build up the command. We don't clean this up because we take
        // ownership in our allocator.
        var command: std.ArrayList([:0]const u8) = .empty;
        errdefer command.deinit(alloc);

        while (iter.next()) |param| {
            const copy = try alloc.dupeZ(u8, param);
            try self._replay_steps.append(alloc, .{ .arg = copy });
            try command.append(alloc, copy);
        }

        if (command.items.len == 0) {
            try self._diagnostics.append(alloc, .{
                .location = try cli.Location.fromIter(iter, alloc),
                .message = try std.fmt.allocPrintSentinel(
                    alloc,
                    "missing command after {s}",
                    .{arg},
                    0,
                ),
            });

            return false;
        }

        // See "command" docs for the implied configurations and why.
        self.@"initial-command" = .{ .direct = command.items };
        self.@"gtk-single-instance" = .false;
        self.@"quit-after-last-window-closed" = true;
        self.@"quit-after-last-window-closed-delay" = null;
        if (self.@"shell-integration" != .none) {
            self.@"shell-integration" = .detect;
        }

        // Do not continue, we consumed everything.
        return false;
    }

    // Keep track of our input args for replay
    try self._replay_steps.append(
        alloc,
        .{ .arg = try alloc.dupeZ(u8, arg) },
    );

    // If we didn't find a special case, continue parsing normally
    return true;
}

fn compatGtkTabsLocation(
    self: *Config,
    alloc: Allocator,
    key: []const u8,
    value: ?[]const u8,
) bool {
    _ = alloc;
    assert(std.mem.eql(u8, key, "gtk-tabs-location"));

    if (std.mem.eql(u8, value orelse "", "hidden")) {
        self.@"window-show-tab-bar" = .never;
        return true;
    }

    return false;
}

fn compatGtkSingleInstance(
    self: *Config,
    alloc: Allocator,
    key: []const u8,
    value: ?[]const u8,
) bool {
    _ = alloc;
    assert(std.mem.eql(u8, key, "gtk-single-instance"));

    if (std.mem.eql(u8, value orelse "", "desktop")) {
        self.@"gtk-single-instance" = .detect;
        return true;
    }

    return false;
}

fn compatCursorInvertFgBg(
    self: *Config,
    alloc: Allocator,
    key: []const u8,
    value_: ?[]const u8,
) bool {
    _ = alloc;
    assert(std.mem.eql(u8, key, "cursor-invert-fg-bg"));

    // We don't do anything if the value is unset, which is technically
    // not EXACTLY the same as prior behavior since it would fallback
    // to doing whatever cursor-color/cursor-text were set to, but
    // I don't want to store what that is separately so this is close
    // enough.
    //
    // Realistically, these fields were mutually exclusive so anyone
    // relying on that behavior should just upgrade to the new
    // cursor-color/cursor-text fields.
    const set = cli.args.parseBool(value_ orelse "t") catch return false;
    if (set) {
        self.@"cursor-color" = .@"cell-foreground";
        self.@"cursor-text" = .@"cell-background";
    }

    return true;
}

fn compatSelectionInvertFgBg(
    self: *Config,
    alloc: Allocator,
    key: []const u8,
    value_: ?[]const u8,
) bool {
    _ = alloc;
    assert(std.mem.eql(u8, key, "selection-invert-fg-bg"));

    const set = cli.args.parseBool(value_ orelse "t") catch return false;
    if (set) {
        self.@"selection-foreground" = .@"cell-background";
        self.@"selection-background" = .@"cell-foreground";
    }

    return true;
}

fn compatBoldIsBright(
    self: *Config,
    alloc: Allocator,
    key: []const u8,
    value_: ?[]const u8,
) bool {
    _ = alloc;
    assert(std.mem.eql(u8, key, "bold-is-bright"));

    const isset = cli.args.parseBool(value_ orelse "t") catch return false;
    if (isset) {
        self.@"bold-color" = .bright;
    }

    return true;
}

fn compatMacOSDockDropBehavior(
    self: *Config,
    alloc: Allocator,
    key: []const u8,
    value: ?[]const u8,
) bool {
    _ = alloc;
    assert(std.mem.eql(u8, key, "macos-dock-drop-behavior"));

    if (std.mem.eql(u8, value orelse "", "window")) {
        self.@"macos-dock-drop-behavior" = .@"new-window";
        return true;
    }

    return false;
}

/// Add a diagnostic message to the config with the given string.
/// This is always added with a location of "none".
pub fn addDiagnosticFmt(
    self: *Config,
    comptime fmt: []const u8,
    args: anytype,
) Allocator.Error!void {
    const alloc = self._arena.?.allocator();
    try self._diagnostics.append(alloc, .{
        .message = try std.fmt.allocPrintSentinel(
            alloc,
            fmt,
            args,
            0,
        ),
    });
}

/// Create a shallow copy of this config. This will share all the memory
/// allocated with the previous config but will have a new arena for
/// any changes or new allocations. The config should have `deinit`
/// called when it is complete.
///
/// Beware: these shallow clones are not meant for a long lifetime,
/// they are just meant to exist temporarily for the duration of some
/// modifications. It is very important that the original config not
/// be deallocated while shallow clones exist.
pub fn shallowClone(self: *const Config, alloc_gpa: Allocator) Config {
    var result = self.*;
    result._arena = .init(alloc_gpa);
    return result;
}

/// Create a copy of the metadata of this configuration but without
/// the actual values. Metadata includes conditional state.
pub fn cloneEmpty(
    self: *const Config,
    alloc_gpa: Allocator,
) Allocator.Error!Config {
    var result = try default(alloc_gpa);
    result._conditional_state = self._conditional_state;
    return result;
}

/// Create a copy of this configuration.
///
/// This will not re-read referenced configuration files and operates
/// purely in-memory.
pub fn clone(
    self: *const Config,
    alloc_gpa: Allocator,
) Allocator.Error!Config {
    // Start with an empty config
    var result = try self.cloneEmpty(alloc_gpa);
    errdefer result.deinit();
    const alloc_arena = result._arena.?.allocator();

    // Copy our values
    inline for (@typeInfo(Config).@"struct".fields) |field| {
        if (!@hasField(Key, field.name)) continue;
        @field(result, field.name) = try cloneValue(
            alloc_arena,
            field.type,
            @field(self, field.name),
        );
    }

    // Copy our diagnostics
    result._diagnostics = try self._diagnostics.clone(alloc_arena);

    // Preserve our replay steps. We copy them exactly to also preserve
    // the exact conditionals required for some steps.
    try result._replay_steps.ensureTotalCapacity(
        alloc_arena,
        self._replay_steps.items.len,
    );
    for (self._replay_steps.items) |item| {
        result._replay_steps.appendAssumeCapacity(
            try item.clone(alloc_arena),
        );
    }
    assert(result._replay_steps.items.len == self._replay_steps.items.len);

    // Copy the conditional set
    result._conditional_set = self._conditional_set;

    return result;
}

fn cloneValue(
    alloc: Allocator,
    comptime T: type,
    src: T,
) Allocator.Error!T {
    // Do known named types first
    switch (T) {
        []const u8 => return try alloc.dupe(u8, src),
        [:0]const u8 => return try alloc.dupeZ(u8, src),

        else => {},
    }

    // If we're a type that can have decls and we have clone, then
    // call clone and be done.
    const t = @typeInfo(T);
    if (t == .@"struct" or t == .@"enum" or t == .@"union") {
        if (@hasDecl(T, "clone")) return try src.clone(alloc);
    }

    // Back into types of types
    switch (t) {
        inline .bool,
        .int,
        .float,
        .@"enum",
        .@"union",
        => return src,

        .optional => |info| return try cloneValue(
            alloc,
            info.child,
            src orelse return null,
        ),

        .@"struct" => |info| {
            // Packed structs we can return directly as copies.
            assert(info.layout == .@"packed");
            return src;
        },

        else => {
            @compileLog(T);
            @compileError("unsupported field type");
        },
    }
}

/// Returns an iterator that goes through each changed field from
/// old to new. The order of old or new do not matter.
pub fn changeIterator(old: *const Config, new: *const Config) ChangeIterator {
    return .{
        .old = old,
        .new = new,
    };
}

/// Returns true if the given key has changed from old to new. This
/// requires the key to be comptime known to make this more efficient.
pub fn changed(self: *const Config, new: *const Config, comptime key: Key) bool {
    // Get the field at comptime
    const field = comptime field: {
        const fields = std.meta.fields(Config);
        for (fields) |field| {
            if (@field(Key, field.name) == key) {
                break :field field;
            }
        }

        unreachable;
    };

    const old_value = @field(self, field.name);
    const new_value = @field(new, field.name);
    return !deepEqual(field.type, old_value, new_value);
}

/// This yields a key for every changed field between old and new.
pub const ChangeIterator = struct {
    old: *const Config,
    new: *const Config,
    i: usize = 0,

    pub fn next(self: *ChangeIterator) ?Key {
        const fields = comptime std.meta.fields(Key);
        while (self.i < fields.len) {
            switch (self.i) {
                inline 0...(fields.len - 1) => |i| {
                    const field = fields[i];
                    const key = @field(Key, field.name);
                    self.i += 1;
                    if (self.old.changed(self.new, key)) return key;
                },

                else => unreachable,
            }
        }

        return null;
    }
};

/// This runs a heuristic to determine if we are likely running
/// Ghostty in a CLI environment. We need this to change some behaviors.
/// We should keep the set of behaviors that depend on this as small
/// as possible because magic sucks, but each place is well documented.
fn probableCliEnvironment() bool {
    switch (builtin.os.tag) {
        // Windows has its own problems, just ignore it for now since
        // its not a real supported target and GTK via WSL2 assuming
        // single instance is probably fine.
        .windows => return false,

        // On macOS, we don't want to detect `open` calls as CLI envs.
        // Our desktop detection on macOS is very accurate due to how
        // processes are launched on macOS, so if we detect we're launched
        // from the app bundle then we're not in a CLI environment.
        .macos => if (internal_os.launchedFromDesktop()) return false,

        else => {},
    }

    // If we have TERM_PROGRAM set to a non-empty value, we assume a graphical
    // terminal environment.
    //
    // TODO: This is not available on WASI without libc due to the memory
    // allocation requirement. This restricts this function to said platforms.
    // To be fair, the legacy getenv path had more restrictive issues (no WASI
    // period, or Windows for that matter).
    if (global.environ().containsUnemptyConstant("TERM_PROGRAM")) return true;

    // CLI arguments makes things probable
    if (global.args().vector.len > 1) return true;

    // Unlikely CLI environment
    return false;
}

/// This is used to "replay" the configuration. See loadTheme for details.
const Replay = struct {
    const Step = union(enum) {
        /// An argument to parse as if it came from the CLI or file.
        arg: [:0]const u8,

        /// A base path to expand relative paths against.
        expand: []const u8,

        /// A conditional argument. This arg is parsed only if all
        /// conditions match (an "AND"). An "OR" can be achieved by
        /// having multiple conditional arg entries.
        conditional_arg: struct {
            conditions: []const Conditional,
            arg: []const u8,
        },

        /// A diagnostic to be added to the new configuration when
        /// replayed. This should only be used for diagnostics that won't
        /// be reproduced during playback. For example, `config-file`
        /// errors are not reloaded so they should be added here.
        ///
        /// Diagnostics cannot be conditional. They are always present
        /// even if the conditionals don't match. This helps users find
        /// errors in their configuration.
        diagnostic: cli.Diagnostic,

        /// The start of a "-e" argument. This marks the end of
        /// traditional configuration and the beginning of the
        /// "-e" initial command magic. This is separate from "arg"
        /// because there are some behaviors unique to this (i.e.
        /// we want to keep this at the end for config-file).
        ///
        /// Note: when "-e" is used, ONLY this is present and
        /// not an additional "arg" with "-e" value.
        @"-e",

        fn clone(
            self: Step,
            alloc: Allocator,
        ) Allocator.Error!Step {
            return switch (self) {
                .@"-e" => self,
                .diagnostic => |v| .{ .diagnostic = try v.clone(alloc) },
                .arg => |v| .{ .arg = try alloc.dupeZ(u8, v) },
                .expand => |v| .{ .expand = try alloc.dupe(u8, v) },
                .conditional_arg => |v| conditional: {
                    var conds = try alloc.alloc(Conditional, v.conditions.len);
                    for (v.conditions, 0..) |cond, i| conds[i] = try cond.clone(alloc);
                    break :conditional .{ .conditional_arg = .{
                        .conditions = conds,
                        .arg = try alloc.dupe(u8, v.arg),
                    } };
                },
            };
        }
    };

    const Iterator = struct {
        const Self = @This();

        config: *Config,
        slice: []const Replay.Step,
        idx: usize = 0,

        pub fn next(self: *Self) ?[]const u8 {
            while (true) {
                if (self.idx >= self.slice.len) return null;
                defer self.idx += 1;
                switch (self.slice[self.idx]) {
                    .expand => |base| self.config.expandPaths(base) catch |err| {
                        // This shouldn't happen because to reach this step
                        // means that it succeeded before. Its possible since
                        // expanding paths is a side effect process that the
                        // world state changed and we can't expand anymore.
                        // In that really unfortunate case, we log a warning.
                        log.warn("error expanding paths err={}", .{err});
                    },

                    .diagnostic => |diag| diag: {
                        // Best effort to clone and append the diagnostic.
                        // If it fails we log a warning and continue.
                        const arena_alloc = self.config._arena.?.allocator();
                        const cloned = diag.clone(arena_alloc) catch |err| {
                            log.warn("error cloning diagnostic err={}", .{err});
                            break :diag;
                        };
                        self.config._diagnostics.append(arena_alloc, cloned) catch |err| {
                            log.warn("error appending diagnostic err={}", .{err});
                            break :diag;
                        };
                    },

                    .conditional_arg => |v| conditional: {
                        // All conditions must match.
                        for (v.conditions) |cond| {
                            if (!self.config._conditional_state.match(cond)) {
                                break :conditional;
                            }
                        }

                        return v.arg;
                    },

                    .arg => |arg| return arg,
                    .@"-e" => return "-e",
                }
            }
        }
    };

    /// Construct a Replay iterator from a slice of replay elements.
    /// This can be used with args.parse and handles intermediate
    /// steps such as expanding relative paths.
    fn iterator(slice: []const Replay.Step, dst: *Config) Iterator {
        return .{ .slice = slice, .config = dst };
    }
};

/// Valid values for confirm-close-surface
/// c_int because it needs to be extern compatible
/// If this is changed, you must also update ghostty.h
pub const ConfirmCloseSurface = enum(c_int) {
    false,
    true,
    always,
};

/// Valid values for custom-shader-animation
/// c_int because it needs to be extern compatible
/// If this is changed, you must also update ghostty.h
pub const CustomShaderAnimation = enum(c_int) {
    false,
    true,
    always,
};

/// Valid values for macos-non-native-fullscreen
/// c_int because it needs to be extern compatible
/// If this is changed, you must also update ghostty.h
pub const NonNativeFullscreen = enum(c_int) {
    false,
    true,
    @"visible-menu",
    @"padded-notch",
};

/// Valid values for fullscreen config option
/// c_int because it needs to be extern compatible
/// If this is changed, you must also update ghostty.h
pub const Fullscreen = enum(c_int) {
    false,
    true,
    @"non-native",
    @"non-native-visible-menu",
    @"non-native-padded-notch",
};

pub const WindowPaddingColor = enum {
    background,
    extend,
    @"extend-always",
};

pub const WindowSubtitle = enum {
    false,
    @"working-directory",
};

pub const LinkPreviews = enum {
    false,
    true,
    osc8,
};

/// See working-directory
pub const WorkingDirectory = union(enum) {
    const Self = @This();

    /// Resolve to the current user's home directory during config finalize.
    home,

    /// Inherit the working directory from the launching process.
    inherit,

    /// Use an explicit working directory path. This may be not be
    /// expanded until finalize is called.
    path: []const u8,

    pub fn parseCLI(self: *Self, alloc: Allocator, input_: ?[]const u8) !void {
        var input = input_ orelse return error.ValueRequired;
        input = std.mem.trim(u8, input, &std.ascii.whitespace);
        if (input.len == 0) return error.ValueRequired;

        // Match path.zig behavior for quoted values.
        if (input.len >= 2 and input[0] == '"' and input[input.len - 1] == '"') {
            input = input[1 .. input.len - 1];
        }

        if (std.mem.eql(u8, input, "home")) {
            self.* = .home;
            return;
        }

        if (std.mem.eql(u8, input, "inherit")) {
            self.* = .inherit;
            return;
        }

        self.* = .{ .path = try alloc.dupe(u8, input) };
    }

    /// Expand tilde paths in .path values.
    pub fn finalize(self: *Self, alloc: Allocator) Allocator.Error!void {
        const path = switch (self.*) {
            .path => |path| path,
            else => return,
        };

        if (!std.mem.startsWith(u8, path, "~/")) return;

        var buf: [std.fs.max_path_bytes]u8 = undefined;
        const expanded = expanded: {
            var environ_map = global.environMap() catch |err| break :expanded err;
            defer environ_map.deinit();
            break :expanded internal_os.expandHome(global.io(), &environ_map, path, &buf);
        } catch |err| {
            log.warn(
                "error expanding home directory for working-directory path={s}: {}",
                .{ path, err },
            );
            return;
        };

        if (std.mem.eql(u8, expanded, path)) return;
        self.* = .{ .path = try alloc.dupe(u8, expanded) };
    }

    pub fn value(self: Self) ?[]const u8 {
        return switch (self) {
            .path => |path| path,
            .home, .inherit => null,
        };
    }

    pub fn clone(self: Self, alloc: Allocator) Allocator.Error!Self {
        return switch (self) {
            .path => |path| .{ .path = try alloc.dupe(u8, path) },
            else => self,
        };
    }

    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        switch (self) {
            .home, .inherit => try formatter.formatEntry([]const u8, @tagName(self)),
            .path => |path| try formatter.formatEntry([]const u8, path),
        }
    }

    test "WorkingDirectory parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var wd: Self = .inherit;

        try wd.parseCLI(alloc, "inherit");
        try testing.expectEqual(.inherit, wd);

        try wd.parseCLI(alloc, "home");
        try testing.expectEqual(.home, wd);

        try wd.parseCLI(alloc, "~/projects/ghostty");
        try testing.expectEqualStrings("~/projects/ghostty", wd.path);

        try wd.parseCLI(alloc, "\"/tmp path\"");
        try testing.expectEqualStrings("/tmp path", wd.path);
    }

    test "WorkingDirectory finalize" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();
        var environ_map = try testing.environ.createMap(testing.allocator);
        defer environ_map.deinit();

        {
            var wd: Self = .{ .path = "~/projects/ghostty" };
            try wd.finalize(alloc);

            var buf: [std.fs.max_path_bytes]u8 = undefined;
            const expected = internal_os.expandHome(
                testing.io,
                &environ_map,
                "~/projects/ghostty",
                &buf,
            ) catch "~/projects/ghostty";
            try testing.expectEqualStrings(expected, wd.value().?);
        }
    }
};

/// Color represents a color using RGB.
///
/// This is a packed struct so that the C API to read color values just
/// works by setting it to a C integer.
pub const Color = struct {
    r: u8,
    g: u8,
    b: u8,

    /// ghostty_config_color_s
    pub const C = extern struct {
        r: u8,
        g: u8,
        b: u8,
    };

    pub fn cval(self: Color) Color.C {
        return .{ .r = self.r, .g = self.g, .b = self.b };
    }

    /// Convert this to the terminal RGB struct
    pub fn toTerminalRGB(self: Color) terminal.color.RGB {
        return .{ .r = self.r, .g = self.g, .b = self.b };
    }

    pub fn parseCLI(input_: ?[]const u8) !Color {
        const input = input_ orelse return error.ValueRequired;
        const rgb: terminal.color.RGB = terminal.color.RGB.parse(input) catch return error.InvalidValue;
        return .{ .r = rgb.r, .g = rgb.g, .b = rgb.b };
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: Color, _: Allocator) error{}!Color {
        return self;
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Color, other: Color) bool {
        return std.meta.eql(self, other);
    }

    /// Used by Formatter
    pub fn formatEntry(self: Color, formatter: formatterpkg.EntryFormatter) !void {
        var buf: [128]u8 = undefined;
        try formatter.formatEntry(
            []const u8,
            try self.formatBuf(&buf),
        );
    }

    /// Format the color as a string.
    pub fn formatBuf(self: Color, buf: []u8) Allocator.Error![]const u8 {
        return std.fmt.bufPrint(
            buf,
            "#{x:0>2}{x:0>2}{x:0>2}",
            .{ self.r, self.g, self.b },
        ) catch error.OutOfMemory;
    }

    test "parseCLI hex" {
        const testing = std.testing;

        try testing.expectEqual(Color{ .r = 0, .g = 0, .b = 0 }, try Color.parseCLI("#000000"));
        try testing.expectEqual(Color{ .r = 10, .g = 11, .b = 12 }, try Color.parseCLI("#0A0B0C"));
        try testing.expectEqual(Color{ .r = 10, .g = 11, .b = 12 }, try Color.parseCLI("0A0B0C"));
        try testing.expectEqual(Color{ .r = 255, .g = 255, .b = 255 }, try Color.parseCLI("FFFFFF"));
        try testing.expectEqual(Color{ .r = 255, .g = 255, .b = 255 }, try Color.parseCLI("FFF"));
        try testing.expectEqual(Color{ .r = 51, .g = 68, .b = 85 }, try Color.parseCLI("#345"));
    }

    test "parseCLI from name" {
        try std.testing.expectEqual(Color{ .r = 0, .g = 0, .b = 0 }, try Color.parseCLI("black"));
    }

    test "formatConfig" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var color: Color = .{ .r = 10, .g = 11, .b = 12 };
        try color.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = #0a0b0c\n", buf.written());
    }

    test "parseCLI with whitespace" {
        const testing = std.testing;
        try testing.expectEqual(
            Color{ .r = 0xAA, .g = 0xBB, .b = 0xCC },
            try Color.parseCLI(" #AABBCC   "),
        );
        try testing.expectEqual(
            Color{ .r = 0, .g = 0, .b = 0 },
            try Color.parseCLI("  black "),
        );
    }
};

/// Represents color values that can also reference special color
/// values such as "cell-foreground" or "cell-background".
pub const TerminalColor = union(enum) {
    color: Color,
    @"cell-foreground",
    @"cell-background",

    pub fn parseCLI(input_: ?[]const u8) !TerminalColor {
        const input = input_ orelse return error.ValueRequired;
        if (std.mem.eql(u8, input, "cell-foreground")) return .@"cell-foreground";
        if (std.mem.eql(u8, input, "cell-background")) return .@"cell-background";
        return .{ .color = try Color.parseCLI(input) };
    }

    pub fn toTerminalRGB(self: TerminalColor) ?terminal.color.RGB {
        return switch (self) {
            .color => |v| v.toTerminalRGB(),
            .@"cell-foreground", .@"cell-background" => null,
        };
    }

    /// Used by Formatter
    pub fn formatEntry(self: TerminalColor, formatter: formatterpkg.EntryFormatter) !void {
        switch (self) {
            .color => try self.color.formatEntry(formatter),

            .@"cell-foreground",
            .@"cell-background",
            => try formatter.formatEntry([:0]const u8, @tagName(self)),
        }
    }

    test "parseCLI" {
        const testing = std.testing;

        try testing.expectEqual(
            TerminalColor{ .color = Color{ .r = 78, .g = 42, .b = 132 } },
            try TerminalColor.parseCLI("#4e2a84"),
        );
        try testing.expectEqual(
            TerminalColor{ .color = Color{ .r = 0, .g = 0, .b = 0 } },
            try TerminalColor.parseCLI("black"),
        );
        try testing.expectEqual(
            TerminalColor.@"cell-foreground",
            try TerminalColor.parseCLI("cell-foreground"),
        );
        try testing.expectEqual(
            TerminalColor.@"cell-background",
            try TerminalColor.parseCLI("cell-background"),
        );

        try testing.expectError(error.InvalidValue, TerminalColor.parseCLI("a"));
    }

    test "formatConfig" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var sc: TerminalColor = .@"cell-foreground";
        try sc.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try testing.expectEqualSlices(u8, "a = cell-foreground\n", buf.written());
    }
};

/// Represents color values that can be used for bold. See `bold-color`.
pub const BoldColor = union(enum) {
    color: Color,
    bright,

    /// Convert to the terminal-native BoldColor type.
    pub fn toTerminal(self: BoldColor) terminal.style.Style.BoldColor {
        return switch (self) {
            .color => |col| .{ .color = col.toTerminalRGB() },
            .bright => .bright,
        };
    }

    pub fn parseCLI(input_: ?[]const u8) !BoldColor {
        const input = input_ orelse return error.ValueRequired;
        if (std.mem.eql(u8, input, "bright")) return .bright;
        return .{ .color = try Color.parseCLI(input) };
    }

    /// Used by Formatter
    pub fn formatEntry(self: BoldColor, formatter: formatterpkg.EntryFormatter) !void {
        switch (self) {
            .color => try self.color.formatEntry(formatter),
            .bright => try formatter.formatEntry(
                [:0]const u8,
                @tagName(self),
            ),
        }
    }

    test "parseCLI" {
        const testing = std.testing;

        try testing.expectEqual(
            BoldColor{ .color = Color{ .r = 78, .g = 42, .b = 132 } },
            try BoldColor.parseCLI("#4e2a84"),
        );
        try testing.expectEqual(
            BoldColor{ .color = Color{ .r = 0, .g = 0, .b = 0 } },
            try BoldColor.parseCLI("black"),
        );
        try testing.expectEqual(
            BoldColor.bright,
            try BoldColor.parseCLI("bright"),
        );

        try testing.expectError(error.InvalidValue, BoldColor.parseCLI("a"));
    }

    test "formatConfig" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var sc: BoldColor = .bright;
        try sc.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try testing.expectEqualSlices(u8, "a = bright\n", buf.written());
    }
};

pub const ColorList = struct {
    const Self = @This();

    colors: std.ArrayList(Color) = .empty,
    colors_c: std.ArrayList(Color.C) = .empty,

    /// ghostty_config_color_list_s
    pub const C = extern struct {
        colors: [*]Color.C,
        len: usize,
    };

    pub fn cval(self: *const Self) C {
        return .{
            .colors = self.colors_c.items.ptr,
            .len = self.colors_c.items.len,
        };
    }

    pub fn parseCLI(
        self: *Self,
        alloc: Allocator,
        input_: ?[]const u8,
    ) !void {
        const input = input_ orelse return error.ValueRequired;
        if (input.len == 0) return error.ValueRequired;

        // Always reset on parse
        self.* = .{};

        // Split the input by commas and parse each color
        var it = std.mem.tokenizeScalar(u8, input, ',');
        var count: usize = 0;
        while (it.next()) |raw| {
            count += 1;
            if (count > 64) return error.InvalidValue;

            // Trim whitespace from each color value
            const trimmed = std.mem.trim(u8, raw, " \t");
            const color = try Color.parseCLI(trimmed);
            try self.colors.append(alloc, color);
            try self.colors_c.append(alloc, color.cval());
        }

        // If no colors were parsed, we need to return an error
        if (self.colors.items.len == 0) return error.InvalidValue;

        assert(self.colors.items.len == self.colors_c.items.len);
    }

    pub fn clone(
        self: *const Self,
        alloc: Allocator,
    ) Allocator.Error!Self {
        return .{
            .colors = try self.colors.clone(alloc),
            .colors_c = try self.colors_c.clone(alloc),
        };
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        const itemsA = self.colors.items;
        const itemsB = other.colors.items;
        if (itemsA.len != itemsB.len) return false;
        for (itemsA, itemsB) |a, b| {
            if (!a.equal(b)) return false;
        } else return true;
    }

    /// Used by Formatter
    pub fn formatEntry(
        self: Self,
        formatter: anytype,
    ) !void {
        // If no items, we want to render an empty field.
        if (self.colors.items.len == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        // Build up the value of our config. Our buffer size should be
        // sized to contain all possible maximum values.
        var buf: [1024]u8 = undefined;
        var writer: std.Io.Writer = .fixed(&buf);
        for (self.colors.items, 0..) |color, i| {
            var color_buf: [128]u8 = undefined;
            const color_str = try color.formatBuf(&color_buf);
            if (i != 0) writer.writeByte(',') catch return error.OutOfMemory;
            writer.writeAll(color_str) catch return error.OutOfMemory;
        }

        try formatter.formatEntry(
            []const u8,
            writer.buffered(),
        );
    }

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var p: Self = .{};
        try p.parseCLI(alloc, "black,white");
        try testing.expectEqual(2, p.colors.items.len);

        // Test whitespace handling
        try p.parseCLI(alloc, "black, white"); // space after comma
        try testing.expectEqual(2, p.colors.items.len);
        try p.parseCLI(alloc, "black , white"); // spaces around comma
        try testing.expectEqual(2, p.colors.items.len);
        try p.parseCLI(alloc, " black , white "); // extra spaces at ends
        try testing.expectEqual(2, p.colors.items.len);

        // Error cases
        try testing.expectError(error.ValueRequired, p.parseCLI(alloc, null));
        try testing.expectError(error.InvalidValue, p.parseCLI(alloc, " "));
    }

    test "format" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var p: Self = .{};
        try p.parseCLI(alloc, "black,white");
        try p.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = #000000,#ffffff\n", buf.written());
    }

    test "clone" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var source: Self = .{};
        try source.parseCLI(alloc, "#ff0000,#00ff00,#0000ff");

        const cloned = try source.clone(alloc);

        try testing.expect(source.equal(cloned));
        try testing.expectEqual(source.colors_c.items.len, cloned.colors_c.items.len);
        for (source.colors_c.items, cloned.colors_c.items) |src_c, clone_c| {
            try testing.expectEqual(src_c.r, clone_c.r);
            try testing.expectEqual(src_c.g, clone_c.g);
            try testing.expectEqual(src_c.b, clone_c.b);
        }
    }
};

/// Palette is the 256 color palette for 256-color mode.
pub const Palette = struct {
    const Self = @This();

    /// The actual value that is updated as we parse.
    value: terminal.color.Palette = terminal.color.default,

    /// Keep track of which indexes were manually set by the user.
    mask: terminal.color.PaletteMask = .initEmpty(),

    /// ghostty_config_palette_s
    pub const C = extern struct {
        colors: [256]Color.C,
    };

    pub fn cval(self: Self) Palette.C {
        var result: Palette.C = undefined;
        for (self.value, 0..) |color, i| {
            result.colors[i] = Color.C{
                .r = color.r,
                .g = color.g,
                .b = color.b,
            };
        }

        return result;
    }

    pub fn parseCLI(
        self: *Self,
        input: ?[]const u8,
    ) !void {
        const value = input orelse return error.ValueRequired;
        const entry = terminal.color.parsePaletteEntry(value) catch |err| switch (err) {
            error.Overflow => return error.Overflow,
            error.InvalidFormat => return error.InvalidValue,
        };
        self.value[entry.index] = entry.color;
        self.mask.set(entry.index);
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: Self, _: Allocator) error{}!Self {
        return self;
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        return std.meta.eql(self, other);
    }

    /// Used by Formatter
    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        var buf: [128]u8 = undefined;
        for (0.., self.value) |k, v| {
            try formatter.formatEntry(
                []const u8,
                std.fmt.bufPrint(
                    &buf,
                    "{d}=#{x:0>2}{x:0>2}{x:0>2}",
                    .{ k, v.r, v.g, v.b },
                ) catch return error.OutOfMemory,
            );
        }
    }

    test "parseCLI" {
        const testing = std.testing;

        var p: Self = .{};
        try p.parseCLI("0=#AABBCC");
        try testing.expect(p.value[0].r == 0xAA);
        try testing.expect(p.value[0].g == 0xBB);
        try testing.expect(p.value[0].b == 0xCC);
        try testing.expect(p.mask.isSet(0));
        try testing.expect(!p.mask.isSet(1));
    }

    test "parseCLI base" {
        const testing = std.testing;

        var p: Self = .{};

        try p.parseCLI("0b1=#014589");
        try p.parseCLI("0o7=#234567");
        try p.parseCLI("0xF=#ABCDEF");

        try testing.expect(p.value[0b1].r == 0x01);
        try testing.expect(p.value[0b1].g == 0x45);
        try testing.expect(p.value[0b1].b == 0x89);

        try testing.expect(p.value[0o7].r == 0x23);
        try testing.expect(p.value[0o7].g == 0x45);
        try testing.expect(p.value[0o7].b == 0x67);

        try testing.expect(p.value[0xF].r == 0xAB);
        try testing.expect(p.value[0xF].g == 0xCD);
        try testing.expect(p.value[0xF].b == 0xEF);

        try testing.expect(p.mask.isSet(0b1));
        try testing.expect(p.mask.isSet(0o7));
        try testing.expect(p.mask.isSet(0xF));
        try testing.expect(!p.mask.isSet(0));
        try testing.expect(!p.mask.isSet(2));
    }

    test "parseCLI overflow" {
        const testing = std.testing;

        var p: Self = .{};
        try testing.expectError(error.Overflow, p.parseCLI("256=#AABBCC"));
        // Mask should remain empty since parsing failed.
        try testing.expectEqual(@as(usize, 0), p.mask.count());
    }

    test "formatConfig" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var list: Self = .{};
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = 0=#1d1f21\n", buf.written()[0..14]);
    }

    test "parseCLI with whitespace" {
        const testing = std.testing;

        var p: Self = .{};
        try p.parseCLI("0 =  #AABBCC");
        try p.parseCLI(" 1= #DDEEFF    ");
        try p.parseCLI("  2  =  #123456 ");

        try testing.expect(p.value[0].r == 0xAA);
        try testing.expect(p.value[0].g == 0xBB);
        try testing.expect(p.value[0].b == 0xCC);

        try testing.expect(p.value[1].r == 0xDD);
        try testing.expect(p.value[1].g == 0xEE);
        try testing.expect(p.value[1].b == 0xFF);

        try testing.expect(p.value[2].r == 0x12);
        try testing.expect(p.value[2].g == 0x34);
        try testing.expect(p.value[2].b == 0x56);

        try testing.expect(p.mask.isSet(0));
        try testing.expect(p.mask.isSet(1));
        try testing.expect(p.mask.isSet(2));
        try testing.expect(!p.mask.isSet(3));
    }
};

/// RepeatableString is a string value that can be repeated to accumulate
/// a list of strings. This isn't called "StringList" because I find that
/// sometimes leads to confusion that it _accepts_ a list such as
/// comma-separated values.
pub const RepeatableString = struct {
    const Self = @This();

    // Allocator for the list is the arena for the parent config.
    list: std.ArrayList([:0]const u8) = .empty,

    // If true, then the next value will clear the list and start over
    // rather than append. This is a bit of a hack but is here to make
    // the font-family set of configurations work with CLI parsing.
    overwrite_next: bool = false,

    pub fn parseCLI(self: *Self, alloc: Allocator, input: ?[]const u8) !void {
        const value = input orelse return error.ValueRequired;

        // Empty value resets the list
        if (value.len == 0) {
            self.list.clearRetainingCapacity();
            return;
        }

        // If we're overwriting then we clear before appending
        if (self.overwrite_next) {
            self.list.clearRetainingCapacity();
            self.overwrite_next = false;
        }

        const copy = try alloc.dupeZ(u8, value);
        try self.list.append(alloc, copy);
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        // Copy the list and all the strings in the list.
        var list = try std.ArrayListUnmanaged([:0]const u8).initCapacity(
            alloc,
            self.list.items.len,
        );
        errdefer {
            for (list.items) |item| alloc.free(item);
            list.deinit(alloc);
        }
        for (self.list.items) |item| {
            const copy = try alloc.dupeZ(u8, item);
            list.appendAssumeCapacity(copy);
        }

        return .{ .list = list };
    }

    /// The number of items in the list
    pub fn count(self: Self) usize {
        return self.list.items.len;
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        const itemsA = self.list.items;
        const itemsB = other.list.items;
        if (itemsA.len != itemsB.len) return false;
        for (itemsA, itemsB) |a, b| {
            if (!std.mem.eql(u8, a, b)) return false;
        } else return true;
    }

    /// Used by Formatter
    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        // If no items, we want to render an empty field.
        if (self.list.items.len == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        for (self.list.items) |value| {
            try formatter.formatEntry([]const u8, value);
        }
    }

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "A");
        try list.parseCLI(alloc, "B");
        try testing.expectEqual(@as(usize, 2), list.list.items.len);

        try list.parseCLI(alloc, "");
        try testing.expectEqual(@as(usize, 0), list.list.items.len);
    }

    test "parseCLI overwrite" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "A");

        // Set our overwrite flag
        list.overwrite_next = true;

        try list.parseCLI(alloc, "B");
        try testing.expectEqual(@as(usize, 1), list.list.items.len);
        try list.parseCLI(alloc, "C");
        try testing.expectEqual(@as(usize, 2), list.list.items.len);
    }

    test "formatConfig empty" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var list: Self = .{};
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = \n", buf.written());
    }

    test "formatConfig single item" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "A");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = A\n", buf.written());
    }

    test "formatConfig multiple items" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "A");
        try list.parseCLI(alloc, "B");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = A\na = B\n", buf.written());
    }
};

/// SelectionWordChars stores the parsed codepoints for word boundary
/// characters used during text selection. The string is parsed once
/// during configuration and stored as u21 codepoints for efficient
/// lookup during selection operations.
pub const SelectionWordChars = struct {
    const Self = @This();

    /// The parsed codepoints. Always includes null (U+0000) at index 0.
    codepoints: []const u21 = &terminal.selection_codepoints.default_word_boundaries,

    pub fn parseCLI(self: *Self, alloc: Allocator, input: ?[]const u8) !void {
        const value = input orelse return error.ValueRequired;

        // Parse string with Zig escape sequence support into codepoints
        var list: std.ArrayList(u21) = .empty;
        defer list.deinit(alloc);

        // Always include null as first boundary
        try list.append(alloc, 0);

        var it = string.codepointIterator(value);
        while (it.next() catch return error.InvalidValue) |codepoint| {
            try list.append(alloc, codepoint);
        }

        self.codepoints = try list.toOwnedSlice(alloc);
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        const copy = try alloc.dupe(u21, self.codepoints);
        return .{ .codepoints = copy };
    }

    /// Compare if two values are equal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        return std.mem.eql(u21, self.codepoints, other.codepoints);
    }

    /// Used by Formatter
    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        // Convert codepoints back to UTF-8 string for display
        var buf: [4096]u8 = undefined;
        var pos: usize = 0;

        // Skip the null character at index 0
        for (self.codepoints[1..]) |codepoint| {
            var utf8_buf: [4]u8 = undefined;
            const len = std.unicode.utf8Encode(codepoint, &utf8_buf) catch continue;
            if (pos + len > buf.len) break;
            @memcpy(buf[pos..][0..len], utf8_buf[0..len]);
            pos += len;
        }

        try formatter.formatEntry([]const u8, buf[0..pos]);
    }

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var chars: Self = .{};
        try chars.parseCLI(alloc, " \t;,");

        // Should have null + 4 characters
        try testing.expectEqual(@as(usize, 5), chars.codepoints.len);
        try testing.expectEqual(@as(u21, 0), chars.codepoints[0]);
        try testing.expectEqual(@as(u21, ' '), chars.codepoints[1]);
        try testing.expectEqual(@as(u21, '\t'), chars.codepoints[2]);
        try testing.expectEqual(@as(u21, ';'), chars.codepoints[3]);
        try testing.expectEqual(@as(u21, ','), chars.codepoints[4]);
    }

    test "parseCLI escape sequences" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        // \t escape should be parsed as tab
        var chars: Self = .{};
        try chars.parseCLI(alloc, " \\t;,");

        try testing.expectEqual(@as(usize, 5), chars.codepoints.len);
        try testing.expectEqual(@as(u21, 0), chars.codepoints[0]);
        try testing.expectEqual(@as(u21, ' '), chars.codepoints[1]);
        try testing.expectEqual(@as(u21, '\t'), chars.codepoints[2]);
        try testing.expectEqual(@as(u21, ';'), chars.codepoints[3]);
        try testing.expectEqual(@as(u21, ','), chars.codepoints[4]);
    }

    test "parseCLI backslash escape" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        // \\ should be parsed as a single backslash
        var chars: Self = .{};
        try chars.parseCLI(alloc, "\\\\;");

        try testing.expectEqual(@as(usize, 3), chars.codepoints.len);
        try testing.expectEqual(@as(u21, 0), chars.codepoints[0]);
        try testing.expectEqual(@as(u21, '\\'), chars.codepoints[1]);
        try testing.expectEqual(@as(u21, ';'), chars.codepoints[2]);
    }

    test "parseCLI unicode escape" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        // \u{2502} should be parsed as │
        var chars: Self = .{};
        try chars.parseCLI(alloc, "\\u{2502};");

        try testing.expectEqual(@as(usize, 3), chars.codepoints.len);
        try testing.expectEqual(@as(u21, 0), chars.codepoints[0]);
        try testing.expectEqual(@as(u21, '│'), chars.codepoints[1]);
        try testing.expectEqual(@as(u21, ';'), chars.codepoints[2]);
    }
};

/// FontVariation is a repeatable configuration value that sets a single
/// font variation value. Font variations are configurations for what
/// are often called "variable fonts." The font files usually end in
/// "-VF.ttf."
///
/// The value for this is in the format of `id=value` where `id` is the
/// 4-character font variation axis identifier and `value` is the
/// floating point value for that axis. For more details on font variations
/// see the MDN font-variation-settings documentation since this copies that
/// behavior almost exactly:
///
/// https://developer.mozilla.org/en-US/docs/Web/CSS/font-variation-settings
pub const RepeatableFontVariation = struct {
    const Self = @This();

    // Allocator for the list is the arena for the parent config.
    list: std.ArrayList(fontpkg.face.Variation) = .empty,

    pub fn parseCLI(self: *Self, alloc: Allocator, input_: ?[]const u8) !void {
        const input = input_ orelse return error.ValueRequired;
        const eql_idx = std.mem.indexOf(u8, input, "=") orelse return error.InvalidValue;
        const whitespace = " \t";
        const key = std.mem.trim(u8, input[0..eql_idx], whitespace);
        const value = std.mem.trim(u8, input[eql_idx + 1 ..], whitespace);
        if (key.len != 4) return error.InvalidValue;
        try self.list.append(alloc, .{
            .id = fontpkg.face.Variation.Id.init(@ptrCast(key.ptr)),
            .value = std.fmt.parseFloat(f64, value) catch return error.InvalidValue,
        });
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        return .{
            .list = try self.list.clone(alloc),
        };
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        const itemsA = self.list.items;
        const itemsB = other.list.items;
        if (itemsA.len != itemsB.len) return false;
        for (itemsA, itemsB) |a, b| {
            if (!std.meta.eql(a, b)) return false;
        } else return true;
    }

    /// Used by Formatter
    pub fn formatEntry(
        self: Self,
        formatter: anytype,
    ) !void {
        if (self.list.items.len == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        var buf: [128]u8 = undefined;
        for (self.list.items) |value| {
            const str = std.fmt.bufPrint(&buf, "{s}={d}", .{
                value.id.str(),
                value.value,
            }) catch return error.OutOfMemory;
            try formatter.formatEntry([]const u8, str);
        }
    }

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "wght=200");
        try list.parseCLI(alloc, "slnt=-15");

        try testing.expectEqual(@as(usize, 2), list.list.items.len);
        try testing.expectEqual(fontpkg.face.Variation{
            .id = fontpkg.face.Variation.Id.init("wght"),
            .value = 200,
        }, list.list.items[0]);
        try testing.expectEqual(fontpkg.face.Variation{
            .id = fontpkg.face.Variation.Id.init("slnt"),
            .value = -15,
        }, list.list.items[1]);
    }

    test "parseCLI with whitespace" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "wght =200");
        try list.parseCLI(alloc, "slnt= -15");

        try testing.expectEqual(@as(usize, 2), list.list.items.len);
        try testing.expectEqual(fontpkg.face.Variation{
            .id = fontpkg.face.Variation.Id.init("wght"),
            .value = 200,
        }, list.list.items[0]);
        try testing.expectEqual(fontpkg.face.Variation{
            .id = fontpkg.face.Variation.Id.init("slnt"),
            .value = -15,
        }, list.list.items[1]);
    }

    test "formatConfig single" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "wght = 200");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = wght=200\n", buf.written());
    }
};

/// Returns true if the given key event would trigger a keybinding
/// if it were to be processed. This is useful for determining if
/// a key event should be sent to the terminal or not.
pub fn keyEventIsBinding(
    self: *Config,
    event: inputpkg.KeyEvent,
) bool {
    switch (event.action) {
        .release => return false,
        .press, .repeat => {},
    }

    // If we have a keybinding for this event then we return true.
    return self.keybind.set.getEvent(event) != null;
}

/// Stores a set of keybinds.
pub const Keybinds = struct {
    set: inputpkg.Binding.Set = .{},

    /// Defined key tables. The default key table is always the root "set",
    /// which allows all table names to be available without reservation.
    tables: std.StringArrayHashMapUnmanaged(inputpkg.Binding.Set) = .empty,

    /// The most recent binding target for `chain=` additions.
    ///
    /// This is intentionally tracked at the Keybinds level so that chains can
    /// apply across table boundaries according to parse order.
    chain_target: union(enum) {
        root,
        table: []const u8,
    } = .root,

    pub fn init(self: *Keybinds, alloc: Allocator) !void {
        // We don't clear the memory because it's in the arena and unlikely
        // to be free-able anyways (since arenas can only clear the last
        // allocated value). This isn't a memory leak because the arena
        // will be freed when the config is freed.
        self.set = .{};
        self.tables = .empty;
        self.chain_target = .root;

        // keybinds for opening and reloading config
        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = ',' }, .mods = inputpkg.ctrlOrSuper(.{ .shift = true }) },
            .{ .reload_config = {} },
        );
        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = ',' }, .mods = inputpkg.ctrlOrSuper(.{}) },
            .{ .open_config = .default },
        );

        {
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .copy } },
                .{ .copy_to_clipboard = .mixed },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .paste } },
                .paste_from_clipboard,
            );

            // On non-MacOS desktop envs (Windows, KDE, Gnome, Xfce), ctrl+insert is an
            // alt keybinding for Copy and shift+ins is an alt keybinding for Paste
            //
            // The order of these blocks is important. The *last* added keybind for a given action is
            // what will display in the menu. We want the more typical keybinds after this block to be
            // the standard
            if (!builtin.target.os.tag.isDarwin()) {
                try self.set.put(
                    alloc,
                    .{ .key = .{ .physical = .insert }, .mods = .{ .ctrl = true } },
                    .{ .copy_to_clipboard = .mixed },
                );
                try self.set.put(
                    alloc,
                    .{ .key = .{ .physical = .insert }, .mods = .{ .shift = true } },
                    .{ .paste_from_clipboard = {} },
                );
            }

            // On macOS we default to super but Linux ctrl+shift since
            // ctrl+c is to kill the process.
            const mods: inputpkg.Mods = if (builtin.target.os.tag.isDarwin())
                .{ .super = true }
            else
                .{ .ctrl = true, .shift = true };

            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'c' }, .mods = mods },
                .{ .copy_to_clipboard = .mixed },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'v' }, .mods = mods },
                .paste_from_clipboard,
                .{ .performable = true },
            );
        }

        // Increase font size mapping for keyboards with dedicated plus keys (like german)
        // Note: this order matters below because the C API will only return
        // the last keybinding for a given action. The macOS app uses this to
        // set the expected keybind for the menu.
        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = '=' }, .mods = inputpkg.ctrlOrSuper(.{}) },
            .{ .increase_font_size = 1 },
        );
        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = '+' }, .mods = inputpkg.ctrlOrSuper(.{}) },
            .{ .increase_font_size = 1 },
        );

        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = '-' }, .mods = inputpkg.ctrlOrSuper(.{}) },
            .{ .decrease_font_size = 1 },
        );
        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = '0' }, .mods = inputpkg.ctrlOrSuper(.{}) },
            .{ .reset_font_size = {} },
        );

        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = 'j' }, .mods = .{ .shift = true, .ctrl = true, .super = true } },
            .{ .write_screen_file = .copy },
        );

        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = 'j' }, .mods = inputpkg.ctrlOrSuper(.{ .shift = true }) },
            .{ .write_screen_file = .paste },
        );

        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = 'j' }, .mods = inputpkg.ctrlOrSuper(.{ .shift = true, .alt = true }) },
            .{ .write_screen_file = .open },
        );

        // Expand Selection
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .arrow_left }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .left },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .arrow_right }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .right },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .arrow_up }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .up },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .arrow_down }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .down },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .page_up }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .page_up },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .page_down }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .page_down },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .home }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .home },
            .{ .performable = true },
        );
        try self.set.putFlags(
            alloc,
            .{ .key = .{ .physical = .end }, .mods = .{ .shift = true } },
            .{ .adjust_selection = .end },
            .{ .performable = true },
        );

        // Tabs common to all platforms
        try self.set.put(
            alloc,
            .{ .key = .{ .physical = .tab }, .mods = .{ .ctrl = true, .shift = true } },
            .{ .previous_tab = {} },
        );
        try self.set.put(
            alloc,
            .{ .key = .{ .physical = .tab }, .mods = .{ .ctrl = true } },
            .{ .next_tab = {} },
        );

        // Windowing
        if (comptime !builtin.target.os.tag.isDarwin()) {
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'n' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .new_window = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'w' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .close_surface = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'q' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .quit = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .f4 }, .mods = .{ .alt = true } },
                .{ .close_window = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 't' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .new_tab = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'w' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .close_tab = .this },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .previous_tab = {} },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .next_tab = {} },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .page_up }, .mods = .{ .ctrl = true } },
                .{ .previous_tab = {} },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .page_down }, .mods = .{ .ctrl = true } },
                .{ .next_tab = {} },
                .{ .performable = true },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'o' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .new_split = .right },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'e' }, .mods = .{ .ctrl = true, .shift = true } },
                .{ .new_split = .down },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = '[' }, .mods = .{ .ctrl = true, .super = true } },
                .{ .goto_split = .previous },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = ']' }, .mods = .{ .ctrl = true, .super = true } },
                .{ .goto_split = .next },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .ctrl = true, .alt = true } },
                .{ .goto_split = .up },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .ctrl = true, .alt = true } },
                .{ .goto_split = .down },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .ctrl = true, .alt = true } },
                .{ .goto_split = .left },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .ctrl = true, .alt = true } },
                .{ .goto_split = .right },
                .{ .performable = true },
            );

            // Resizing splits
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .super = true, .ctrl = true, .shift = true } },
                .{ .resize_split = .{ .up, 10 } },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .super = true, .ctrl = true, .shift = true } },
                .{ .resize_split = .{ .down, 10 } },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .super = true, .ctrl = true, .shift = true } },
                .{ .resize_split = .{ .left, 10 } },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .super = true, .ctrl = true, .shift = true } },
                .{ .resize_split = .{ .right, 10 } },
                .{ .performable = true },
            );

            // Viewport scrolling
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .home }, .mods = .{ .shift = true } },
                .{ .scroll_to_top = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .end }, .mods = .{ .shift = true } },
                .{ .scroll_to_bottom = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .page_up }, .mods = .{ .shift = true } },
                .{ .scroll_page_up = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .page_down }, .mods = .{ .shift = true } },
                .{ .scroll_page_down = {} },
            );

            // Semantic prompts
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .shift = true, .ctrl = true } },
                .{ .jump_to_prompt = -1 },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .shift = true, .ctrl = true } },
                .{ .jump_to_prompt = 1 },
            );

            // Move tab
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .page_up }, .mods = .{ .shift = true, .ctrl = true } },
                .{ .move_tab = -1 },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .page_down }, .mods = .{ .shift = true, .ctrl = true } },
                .{ .move_tab = 1 },
                .{ .performable = true },
            );

            // Search
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'f' }, .mods = .{ .ctrl = true, .shift = true } },
                .start_search,
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .escape } },
                .end_search,
                .{ .performable = true },
            );

            // Inspector, matching Chromium
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'i' }, .mods = .{ .shift = true, .ctrl = true } },
                .{ .inspector = .toggle },
            );

            // Terminal
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'a' }, .mods = .{ .shift = true, .ctrl = true } },
                .{ .select_all = {} },
            );

            // Selection clipboard paste
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .insert }, .mods = .{ .shift = true } },
                .{ .paste_from_selection = {} },
            );
        }
        {
            // On macOS we default to super but everywhere else
            // is alt.
            const mods: inputpkg.Mods = if (builtin.target.os.tag.isDarwin())
                .{ .super = true }
            else
                .{ .alt = true };

            // Cmd/Alt+N for goto tab N
            const start: u21 = '1';
            const end: u21 = '8';
            comptime var i: u21 = start;
            inline while (i <= end) : (i += 1) {
                // We register BOTH the physical `digit_N` key and the unicode
                // `N` key. This allows most keyboard layouts to work with
                // this shortcut. Namely, AZERTY doesn't produce unicode `N`
                // for their digit keys (they're on shifted keys on the same
                // physical keys).

                try self.set.putFlags(
                    alloc,
                    .{
                        .key = .{ .physical = @field(
                            inputpkg.Key,
                            std.fmt.comptimePrint("digit_{u}", .{i}),
                        ) },
                        .mods = mods,
                    },
                    .{ .goto_tab = (i - start) + 1 },
                    .{
                        // On macOS we keep this not performable so that the
                        // keyboard shortcuts in tabs work. In the future the
                        // correct fix is to fix the reverse mapping lookup
                        // to allow us to lookup performable keybinds
                        // conditionally.
                        .performable = !builtin.target.os.tag.isDarwin(),
                    },
                );

                // Important: this must be the LAST binding set so that the
                // libghostty trigger API returns this one for the action,
                // so that things like the macOS tab bar key equivalent label
                // work properly.
                try self.set.putFlags(
                    alloc,
                    .{
                        .key = .{ .unicode = i },
                        .mods = mods,
                    },
                    .{ .goto_tab = (i - start) + 1 },
                    .{
                        .performable = !builtin.target.os.tag.isDarwin(),
                    },
                );
            }
            try self.set.putFlags(
                alloc,
                .{
                    .key = .{ .unicode = '9' },
                    .mods = mods,
                },
                .{ .last_tab = {} },
                .{
                    // See comment above with the numeric goto_tab
                    .performable = !builtin.target.os.tag.isDarwin(),
                },
            );
        }

        // Toggle fullscreen
        try self.set.put(
            alloc,
            .{ .key = .{ .physical = .enter }, .mods = inputpkg.ctrlOrSuper(.{}) },
            .{ .toggle_fullscreen = {} },
        );

        // Toggle zoom a split
        try self.set.put(
            alloc,
            .{ .key = .{ .physical = .enter }, .mods = inputpkg.ctrlOrSuper(.{ .shift = true }) },
            .{ .toggle_split_zoom = {} },
        );

        // Toggle command palette, matches VSCode
        try self.set.put(
            alloc,
            .{ .key = .{ .unicode = 'p' }, .mods = inputpkg.ctrlOrSuper(.{ .shift = true }) },
            .toggle_command_palette,
        );

        // Mac-specific keyboard bindings.
        if (comptime builtin.target.os.tag.isDarwin()) {
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'q' }, .mods = .{ .super = true } },
                .{ .quit = {} },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'k' }, .mods = .{ .super = true } },
                .{ .clear_screen = {} },
                .{ .performable = true },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'a' }, .mods = .{ .super = true } },
                .{ .select_all = {} },
            );

            // Undo/redo
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 't' }, .mods = .{ .super = true, .shift = true } },
                .{ .undo = {} },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'z' }, .mods = .{ .super = true } },
                .{ .undo = {} },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'z' }, .mods = .{ .super = true, .shift = true } },
                .{ .redo = {} },
                .{ .performable = true },
            );

            // Viewport scrolling
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .home }, .mods = .{ .super = true } },
                .{ .scroll_to_top = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .end }, .mods = .{ .super = true } },
                .{ .scroll_to_bottom = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .page_up }, .mods = .{ .super = true } },
                .{ .scroll_page_up = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .page_down }, .mods = .{ .super = true } },
                .{ .scroll_page_down = {} },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'j' }, .mods = .{ .super = true } },
                .{ .scroll_to_selection = {} },
                .{ .performable = true },
            );

            // Semantic prompts
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .super = true, .shift = true } },
                .{ .jump_to_prompt = -1 },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .super = true, .shift = true } },
                .{ .jump_to_prompt = 1 },
            );

            // Mac windowing
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'n' }, .mods = .{ .super = true } },
                .{ .new_window = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'w' }, .mods = .{ .super = true } },
                .{ .close_surface = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'w' }, .mods = .{ .super = true, .alt = true } },
                .{ .close_tab = .this },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'w' }, .mods = .{ .super = true, .shift = true } },
                .{ .close_window = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'w' }, .mods = .{ .super = true, .shift = true, .alt = true } },
                .{ .close_all_windows = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 't' }, .mods = .{ .super = true } },
                .{ .new_tab = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = '[' }, .mods = .{ .super = true, .shift = true } },
                .{ .previous_tab = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = ']' }, .mods = .{ .super = true, .shift = true } },
                .{ .next_tab = {} },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'd' }, .mods = .{ .super = true } },
                .{ .new_split = .right },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'd' }, .mods = .{ .super = true, .shift = true } },
                .{ .new_split = .down },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = '[' }, .mods = .{ .super = true } },
                .{ .goto_split = .previous },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = ']' }, .mods = .{ .super = true } },
                .{ .goto_split = .next },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .super = true, .alt = true } },
                .{ .goto_split = .up },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .super = true, .alt = true } },
                .{ .goto_split = .down },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .super = true, .alt = true } },
                .{ .goto_split = .left },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .super = true, .alt = true } },
                .{ .goto_split = .right },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .super = true, .ctrl = true } },
                .{ .resize_split = .{ .up, 10 } },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .super = true, .ctrl = true } },
                .{ .resize_split = .{ .down, 10 } },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .super = true, .ctrl = true } },
                .{ .resize_split = .{ .left, 10 } },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .super = true, .ctrl = true } },
                .{ .resize_split = .{ .right, 10 } },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = '=' }, .mods = .{ .super = true, .ctrl = true } },
                .{ .equalize_splits = {} },
            );

            // Jump to prompt, matches Terminal.app
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_up }, .mods = .{ .super = true } },
                .{ .jump_to_prompt = -1 },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_down }, .mods = .{ .super = true } },
                .{ .jump_to_prompt = 1 },
            );

            // Search
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'f' }, .mods = .{ .super = true } },
                .start_search,
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'e' }, .mods = .{ .super = true } },
                .search_selection,
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'f' }, .mods = .{ .super = true, .shift = true } },
                .end_search,
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .physical = .escape } },
                .end_search,
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'g' }, .mods = .{ .super = true } },
                .{ .navigate_search = .next },
                .{ .performable = true },
            );
            try self.set.putFlags(
                alloc,
                .{ .key = .{ .unicode = 'g' }, .mods = .{ .super = true, .shift = true } },
                .{ .navigate_search = .previous },
                .{ .performable = true },
            );

            // Inspector, matching Chromium
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'i' }, .mods = .{ .alt = true, .super = true } },
                .{ .inspector = .toggle },
            );

            // Alternate keybind, common to Mac programs
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'f' }, .mods = .{ .super = true, .ctrl = true } },
                .{ .toggle_fullscreen = {} },
            );

            // Selection clipboard paste, matches Terminal.app
            try self.set.put(
                alloc,
                .{ .key = .{ .unicode = 'v' }, .mods = .{ .super = true, .shift = true } },
                .{ .paste_from_selection = {} },
            );

            // "Natural text editing" keybinds. This forces these keys to go back
            // to legacy encoding (not fixterms). It seems macOS users more than
            // others are used to these keys so we set them as defaults. If
            // people want to get back to the fixterm encoding they can set
            // the keybinds to `unbind`.
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .super = true } },
                .{ .text = "\\x05" },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .super = true } },
                .{ .text = "\\x01" },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .backspace }, .mods = .{ .super = true } },
                .{ .text = "\\x15" },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_left }, .mods = .{ .alt = true } },
                .{ .esc = "b" },
            );
            try self.set.put(
                alloc,
                .{ .key = .{ .physical = .arrow_right }, .mods = .{ .alt = true } },
                .{ .esc = "f" },
            );
        }
    }

    pub fn parseCLI(self: *Keybinds, alloc: Allocator, input: ?[]const u8) !void {
        var copy: ?[]u8 = null;
        const value = value: {
            const value = input orelse return error.ValueRequired;

            // If we don't have a colon, use the value as-is, no copy
            if (std.mem.indexOf(u8, value, ":") == null)
                break :value value;

            // If we have a colon, we copy the whole value for now. We could
            // do this more efficiently later if we wanted to.
            const buf = try alloc.alloc(u8, value.len);
            copy = buf;

            @memcpy(buf, value);
            break :value buf;
        };
        errdefer if (copy) |v| alloc.free(v);

        // Check for special values
        if (value.len == 0) {
            log.info("config has 'keybind =', using default keybinds", .{});
            try self.init(alloc);
            return;
        }

        if (std.mem.eql(u8, value, "clear")) {
            // We don't clear the memory because its in the arena and unlikely
            // to be free-able anyways (since arenas can only clear the last
            // allocated value). This isn't a memory leak because the arena
            // will be freed when the config is freed.
            log.info("config has 'keybind = clear', all keybinds cleared", .{});
            self.set = .{};
            self.tables = .empty;
            self.chain_target = .root;
            return;
        }

        // Check for table syntax: "name/" or "name/binding"
        // We look for '/' only before the first '=' to avoid matching
        // action arguments like "foo=text:/hello".
        const eq_idx = std.mem.indexOfScalar(u8, value, '=') orelse value.len;
        if (std.mem.indexOfScalar(u8, value[0..eq_idx], '/')) |slash_idx| table: {
            const table_name = value[0..slash_idx];

            // Length zero is valid, so you can set `/=action` for the slash key
            if (table_name.len == 0) break :table;

            // Ignore '+', '>' because they can be part of sequences and
            // triggers. This lets things like `ctrl+/=action` work.
            if (std.mem.indexOfAny(
                u8,
                table_name,
                "+>",
            ) != null) break :table;

            const binding = value[slash_idx + 1 ..];

            // Get or create the table
            const gop = try self.tables.getOrPut(alloc, table_name);
            if (!gop.found_existing) {
                // We need to copy our table name into the arena
                // for valid lookups later.
                gop.key_ptr.* = try alloc.dupe(u8, table_name);
                gop.value_ptr.* = .{};
            }

            // If there's no binding after the slash, this is a table
            // definition/clear command
            if (binding.len == 0) {
                log.debug("config has 'keybind = {s}/', table cleared", .{table_name});
                gop.value_ptr.* = .{};
                self.chain_target = .root;
                return;
            }

            // Chains are only allowed at the root level. Their target is
            // tracked globally by parse order in `self.chain_target`.
            if (std.mem.startsWith(u8, binding, "chain=")) {
                return error.InvalidFormat;
            }

            // Parse and add the binding to the table
            try gop.value_ptr.parseAndPut(alloc, binding);
            self.chain_target = .{ .table = gop.key_ptr.* };
            return;
        }

        if (std.mem.startsWith(u8, value, "chain=")) {
            switch (self.chain_target) {
                .root => try self.set.parseAndPut(alloc, value),
                .table => |table_name| {
                    const table = self.tables.getPtr(table_name) orelse {
                        self.chain_target = .root;
                        return error.InvalidFormat;
                    };
                    try table.parseAndPut(alloc, value);
                },
            }
            return;
        }

        // Parse into default set
        try self.set.parseAndPut(alloc, value);
        self.chain_target = .root;
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Keybinds, alloc: Allocator) Allocator.Error!Keybinds {
        var tables: std.StringArrayHashMapUnmanaged(inputpkg.Binding.Set) = .empty;
        try tables.ensureTotalCapacity(alloc, @intCast(self.tables.count()));
        var it = self.tables.iterator();
        while (it.next()) |entry| {
            const key = try alloc.dupe(u8, entry.key_ptr.*);
            tables.putAssumeCapacity(key, try entry.value_ptr.clone(alloc));
        }

        return .{
            .set = try self.set.clone(alloc),
            .tables = tables,
        };
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Keybinds, other: Keybinds) bool {
        if (!equalSet(&self.set, &other.set)) return false;

        // Compare tables
        if (self.tables.count() != other.tables.count()) return false;

        var it = self.tables.iterator();
        while (it.next()) |entry| {
            const other_set = other.tables.get(entry.key_ptr.*) orelse return false;
            if (!equalSet(entry.value_ptr, &other_set)) return false;
        }

        return true;
    }

    fn equalSet(
        self: *const inputpkg.Binding.Set,
        other: *const inputpkg.Binding.Set,
    ) bool {
        // Two keybinds are considered equal if their primary bindings
        // are the same. We don't compare reverse mappings and such.
        const self_map = &self.bindings;
        const other_map = &other.bindings;

        // If the count of mappings isn't identical they can't be equal
        if (self_map.count() != other_map.count()) return false;

        var it = self_map.iterator();
        while (it.next()) |self_entry| {
            // If the trigger isn't in the other map, they can't be equal
            const other_entry = other_map.getEntry(self_entry.key_ptr.*) orelse
                return false;

            // If the entry types are different, they can't be equal
            if (std.meta.activeTag(self_entry.value_ptr.*) !=
                std.meta.activeTag(other_entry.value_ptr.*)) return false;

            switch (self_entry.value_ptr.*) {
                // They're equal if both leader sets are equal.
                .leader => if (!equalSet(
                    self_entry.value_ptr.*.leader,
                    other_entry.value_ptr.*.leader,
                )) return false,

                // Actions are compared by field directly
                .leaf => {
                    const self_leaf = self_entry.value_ptr.*.leaf;
                    const other_leaf = other_entry.value_ptr.*.leaf;

                    if (!deepEqual(
                        inputpkg.Binding.Set.Leaf,
                        self_leaf,
                        other_leaf,
                    )) return false;
                },

                .leaf_chained => {
                    const self_chain = self_entry.value_ptr.*.leaf_chained;
                    const other_chain = other_entry.value_ptr.*.leaf_chained;

                    if (self_chain.flags != other_chain.flags) return false;
                    if (self_chain.actions.items.len != other_chain.actions.items.len) return false;
                    for (self_chain.actions.items, other_chain.actions.items) |a1, a2| {
                        if (!deepEqual(
                            inputpkg.Binding.Action,
                            a1,
                            a2,
                        )) return false;
                    }
                },
            }
        }

        return true;
    }

    /// Like formatEntry but has an option to include docs.
    pub fn formatEntryDocs(self: Keybinds, formatter: formatterpkg.EntryFormatter, docs: bool) !void {
        if (self.set.bindings.count() == 0 and self.tables.count() == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        var buf: [1024]u8 = undefined;

        // Format root set bindings
        var iter = self.set.bindings.iterator();
        while (iter.next()) |next| {
            const k = next.key_ptr.*;
            const v = next.value_ptr.*;
            if (docs) {
                try formatter.writer.writeAll("\n");
                const name = @tagName(v);
                inline for (@typeInfo(help_strings.KeybindAction).@"struct".decls) |decl| {
                    if (std.mem.eql(u8, decl.name, name)) {
                        const help = @field(help_strings.KeybindAction, decl.name);
                        try formatter.writer.writeAll("# " ++ decl.name ++ "\n");
                        var lines = std.mem.splitScalar(u8, help, '\n');
                        while (lines.next()) |line| {
                            try formatter.writer.writeAll("#   ");
                            try formatter.writer.writeAll(line);
                            try formatter.writer.writeAll("\n");
                        }
                        break;
                    }
                }
            }

            var writer: std.Io.Writer = .fixed(&buf);
            writer.print("{f}", .{k}) catch return error.OutOfMemory;
            try v.formatEntries(&writer, formatter);
        }

        // Format table bindings
        var table_iter = self.tables.iterator();
        while (table_iter.next()) |table_entry| {
            const table_name = table_entry.key_ptr.*;
            const table_set = table_entry.value_ptr.*;

            var binding_iter = table_set.bindings.iterator();
            while (binding_iter.next()) |next| {
                const k = next.key_ptr.*;
                const v = next.value_ptr.*;

                var writer: std.Io.Writer = .fixed(&buf);
                writer.print("{s}/{f}", .{ table_name, k }) catch return error.OutOfMemory;
                try v.formatEntries(&writer, formatter);
            }
        }
    }

    /// Used by Formatter
    pub fn formatEntry(self: Keybinds, formatter: formatterpkg.EntryFormatter) !void {
        try self.formatEntryDocs(formatter, false);
    }

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var set: Keybinds = .{};
        try set.parseCLI(alloc, "shift+a=copy_to_clipboard");
        try set.parseCLI(alloc, "shift+a=csi:hello");
    }

    test "formatConfig single" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Keybinds = .{};
        try list.parseCLI(alloc, "shift+a=csi:hello");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = shift+a=csi:hello\n", buf.written());
    }

    // Regression test for https://github.com/ghostty-org/ghostty/issues/2734
    test "formatConfig multiple items" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Keybinds = .{};
        try list.parseCLI(alloc, "ctrl+z>1=goto_tab:1");
        try list.parseCLI(alloc, "ctrl+z>2=goto_tab:2");
        try list.formatEntry(formatterpkg.entryFormatter("keybind", &buf.writer));

        // Note they turn into translated keys because they match
        // their ASCII mapping.
        const want =
            \\keybind = ctrl+z>1=goto_tab:1
            \\keybind = ctrl+z>2=goto_tab:2
            \\
        ;
        try std.testing.expectEqualStrings(want, buf.written());
    }

    test "formatConfig multiple items nested" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Keybinds = .{};
        try list.parseCLI(alloc, "ctrl+a>ctrl+b>n=new_window");
        try list.parseCLI(alloc, "ctrl+a>ctrl+b>w=close_window");
        try list.parseCLI(alloc, "ctrl+a>ctrl+c>t=new_tab");
        try list.parseCLI(alloc, "ctrl+b>ctrl+d>a=previous_tab");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));

        // NB: This does not currently retain the order of the keybinds.
        const want =
            \\a = ctrl+a>ctrl+b>n=new_window
            \\a = ctrl+a>ctrl+b>w=close_window
            \\a = ctrl+a>ctrl+c>t=new_tab
            \\a = ctrl+b>ctrl+d>a=previous_tab
            \\
        ;
        try std.testing.expectEqualStrings(want, buf.written());
    }

    test "parseCLI table definition" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Define a table by adding a binding to it
        try keybinds.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");
        try testing.expectEqual(1, keybinds.tables.count());
        try testing.expect(keybinds.tables.contains("foo"));

        const table = keybinds.tables.get("foo").?;
        try testing.expectEqual(1, table.bindings.count());
    }

    test "parseCLI table clear" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Add a binding to a table
        try keybinds.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");
        try testing.expectEqual(1, keybinds.tables.get("foo").?.bindings.count());

        // Clear the table with "foo/"
        try keybinds.parseCLI(alloc, "foo/");
        try testing.expectEqual(0, keybinds.tables.get("foo").?.bindings.count());
    }

    test "parseCLI table multiple bindings" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        try keybinds.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");
        try keybinds.parseCLI(alloc, "foo/shift+b=paste_from_clipboard");
        try keybinds.parseCLI(alloc, "bar/ctrl+c=close_window");

        try testing.expectEqual(2, keybinds.tables.count());
        try testing.expectEqual(2, keybinds.tables.get("foo").?.bindings.count());
        try testing.expectEqual(1, keybinds.tables.get("bar").?.bindings.count());
    }

    test "parseCLI table does not affect root set" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        try keybinds.parseCLI(alloc, "shift+a=copy_to_clipboard");
        try keybinds.parseCLI(alloc, "foo/shift+b=paste_from_clipboard");

        // Root set should have the first binding
        try testing.expectEqual(1, keybinds.set.bindings.count());
        // Table should have the second binding
        try testing.expectEqual(1, keybinds.tables.get("foo").?.bindings.count());
    }

    test "parseCLI table empty name is invalid" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};
        try testing.expectError(error.InvalidFormat, keybinds.parseCLI(alloc, "/shift+a=copy_to_clipboard"));
    }

    test "parseCLI table with key sequence" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Key sequences should work within tables
        try keybinds.parseCLI(alloc, "foo/ctrl+a>ctrl+b=new_window");

        const table = keybinds.tables.get("foo").?;
        try testing.expectEqual(1, table.bindings.count());
    }

    test "parseCLI slash in action argument is not a table" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // A slash after the = should not be interpreted as a table delimiter
        try keybinds.parseCLI(alloc, "ctrl+a=text:/hello");

        // Should be in root set, not a table
        try testing.expectEqual(1, keybinds.set.bindings.count());
        try testing.expectEqual(0, keybinds.tables.count());
    }

    test "parseCLI slash as key with modifier is not a table" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // ctrl+/ should be parsed as a keybind with '/' as the key, not a table
        try keybinds.parseCLI(alloc, "ctrl+/=text:foo");

        // Should be in root set, not a table
        try testing.expectEqual(1, keybinds.set.bindings.count());
        try testing.expectEqual(0, keybinds.tables.count());
    }

    test "parseCLI shift+slash as key is not a table" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // shift+/ should be parsed as a keybind, not a table
        try keybinds.parseCLI(alloc, "shift+/=ignore");

        // Should be in root set, not a table
        try testing.expectEqual(1, keybinds.set.bindings.count());
        try testing.expectEqual(0, keybinds.tables.count());
    }

    test "parseCLI bare slash as key is not a table" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Bare / as a key should work (empty table name is rejected)
        try keybinds.parseCLI(alloc, "/=text:foo");

        // Should be in root set, not a table
        try testing.expectEqual(1, keybinds.set.bindings.count());
        try testing.expectEqual(0, keybinds.tables.count());
    }

    test "parseCLI slash in key sequence is not a table" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Key sequence ending with / should work
        try keybinds.parseCLI(alloc, "ctrl+a>ctrl+/=new_window");

        // Should be in root set, not a table
        try testing.expectEqual(1, keybinds.set.bindings.count());
        try testing.expectEqual(0, keybinds.tables.count());
    }

    test "parseCLI table with slash in binding" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Table with a binding that uses / as the key
        try keybinds.parseCLI(alloc, "mytable//=text:foo");

        // Should be in the table
        try testing.expectEqual(0, keybinds.set.bindings.count());
        try testing.expectEqual(1, keybinds.tables.count());
        try testing.expect(keybinds.tables.contains("mytable"));
        try testing.expectEqual(1, keybinds.tables.get("mytable").?.bindings.count());
    }

    test "parseCLI table with sequence containing slash" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Table with a key sequence that ends with /
        try keybinds.parseCLI(alloc, "mytable/a>/=new_window");

        // Should be in the table
        try testing.expectEqual(0, keybinds.set.bindings.count());
        try testing.expectEqual(1, keybinds.tables.count());
        try testing.expect(keybinds.tables.contains("mytable"));
    }

    test "parseCLI chain without prior parsed binding is invalid" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        try testing.expectError(
            error.InvalidFormat,
            keybinds.parseCLI(alloc, "chain=new_tab"),
        );
    }

    test "parseCLI table chain syntax is invalid" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        try keybinds.parseCLI(alloc, "foo/a=text:hello");
        try testing.expectError(
            error.InvalidFormat,
            keybinds.parseCLI(alloc, "foo/chain=deactivate_key_table"),
        );
    }

    test "parseCLI chain applies to most recent table binding" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        try keybinds.parseCLI(alloc, "ctrl+n=activate_key_table:foo");
        try keybinds.parseCLI(alloc, "foo/a=text:hello");
        try keybinds.parseCLI(alloc, "chain=deactivate_key_table");

        const root_entry = keybinds.set.get(.{
            .mods = .{ .ctrl = true },
            .key = .{ .unicode = 'n' },
        }).?.value_ptr.*;
        try testing.expect(root_entry == .leaf);
        try testing.expect(root_entry.leaf.action == .activate_key_table);

        const foo_entry = keybinds.tables.get("foo").?.get(.{
            .key = .{ .unicode = 'a' },
        }).?.value_ptr.*;
        try testing.expect(foo_entry == .leaf_chained);
        try testing.expectEqual(@as(usize, 2), foo_entry.leaf_chained.actions.items.len);
        try testing.expect(foo_entry.leaf_chained.actions.items[0] == .text);
        try testing.expect(foo_entry.leaf_chained.actions.items[1] == .deactivate_key_table);
    }

    test "clone with tables" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};
        try keybinds.parseCLI(alloc, "shift+a=copy_to_clipboard");
        try keybinds.parseCLI(alloc, "foo/shift+b=paste_from_clipboard");
        try keybinds.parseCLI(alloc, "bar/ctrl+c=close_window");

        const cloned = try keybinds.clone(alloc);

        // Verify the clone has the same structure
        try testing.expectEqual(keybinds.set.bindings.count(), cloned.set.bindings.count());
        try testing.expectEqual(keybinds.tables.count(), cloned.tables.count());
        try testing.expectEqual(
            keybinds.tables.get("foo").?.bindings.count(),
            cloned.tables.get("foo").?.bindings.count(),
        );
        try testing.expectEqual(
            keybinds.tables.get("bar").?.bindings.count(),
            cloned.tables.get("bar").?.bindings.count(),
        );
    }

    test "equal with tables" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds1: Keybinds = .{};
        try keybinds1.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");

        var keybinds2: Keybinds = .{};
        try keybinds2.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");

        try testing.expect(keybinds1.equal(keybinds2));
    }

    test "equal with tables different table count" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds1: Keybinds = .{};
        try keybinds1.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");

        var keybinds2: Keybinds = .{};
        try keybinds2.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");
        try keybinds2.parseCLI(alloc, "bar/shift+b=paste_from_clipboard");

        try testing.expect(!keybinds1.equal(keybinds2));
    }

    test "equal with tables different table names" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds1: Keybinds = .{};
        try keybinds1.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");

        var keybinds2: Keybinds = .{};
        try keybinds2.parseCLI(alloc, "bar/shift+a=copy_to_clipboard");

        try testing.expect(!keybinds1.equal(keybinds2));
    }

    test "equal with tables different bindings" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds1: Keybinds = .{};
        try keybinds1.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");

        var keybinds2: Keybinds = .{};
        try keybinds2.parseCLI(alloc, "foo/shift+b=paste_from_clipboard");

        try testing.expect(!keybinds1.equal(keybinds2));
    }

    test "formatEntry with tables" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};
        try keybinds.parseCLI(alloc, "foo/shift+a=csi:hello");
        try keybinds.formatEntry(formatterpkg.entryFormatter("keybind", &buf.writer));

        try testing.expectEqualStrings("keybind = foo/shift+a=csi:hello\n", buf.written());
    }

    test "formatEntry with tables and root set" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};
        try keybinds.parseCLI(alloc, "shift+b=csi:world");
        try keybinds.parseCLI(alloc, "foo/shift+a=csi:hello");
        try keybinds.formatEntry(formatterpkg.entryFormatter("keybind", &buf.writer));

        const output = buf.written();
        try testing.expect(std.mem.indexOf(u8, output, "keybind = shift+b=csi:world\n") != null);
        try testing.expect(std.mem.indexOf(u8, output, "keybind = foo/shift+a=csi:hello\n") != null);
    }

    test "parseCLI clear clears tables" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Add bindings to root set and tables
        try keybinds.parseCLI(alloc, "shift+a=copy_to_clipboard");
        try keybinds.parseCLI(alloc, "foo/shift+b=paste_from_clipboard");
        try keybinds.parseCLI(alloc, "bar/ctrl+c=close_window");

        try testing.expectEqual(1, keybinds.set.bindings.count());
        try testing.expectEqual(2, keybinds.tables.count());

        // Clear all keybinds
        try keybinds.parseCLI(alloc, "clear");

        // Both root set and tables should be cleared
        try testing.expectEqual(0, keybinds.set.bindings.count());
        try testing.expectEqual(0, keybinds.tables.count());
    }

    test "parseCLI reset clears tables" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var keybinds: Keybinds = .{};

        // Add bindings to tables
        try keybinds.parseCLI(alloc, "foo/shift+a=copy_to_clipboard");
        try keybinds.parseCLI(alloc, "bar/shift+b=paste_from_clipboard");

        try testing.expectEqual(2, keybinds.tables.count());

        // Reset to defaults (empty value)
        try keybinds.parseCLI(alloc, "");

        // Tables should be cleared, root set has defaults
        try testing.expectEqual(0, keybinds.tables.count());
        try testing.expect(keybinds.set.bindings.count() > 0);
    }
};

/// See "font-codepoint-map" for documentation.
pub const RepeatableCodepointMap = struct {
    const Self = @This();

    map: fontpkg.CodepointMap = .{},

    pub fn parseCLI(self: *Self, alloc: Allocator, input_: ?[]const u8) !void {
        const input = input_ orelse return error.ValueRequired;
        const eql_idx = std.mem.indexOf(u8, input, "=") orelse return error.InvalidValue;
        const whitespace = " \t";
        const key = std.mem.trim(u8, input[0..eql_idx], whitespace);
        const value = std.mem.trim(u8, input[eql_idx + 1 ..], whitespace);
        const valueZ = try alloc.dupeZ(u8, value);

        var p: UnicodeRangeParser = .{ .input = key };
        while (try p.next()) |range| {
            try self.map.add(alloc, .{
                .range = range,
                .descriptor = .{
                    .family = valueZ,
                    .monospace = false, // we allow any font
                },
            });
        }
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        return .{ .map = try self.map.clone(alloc) };
    }

    /// Compare if two of our value are equal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        const itemsA = self.map.list.slice();
        const itemsB = other.map.list.slice();
        if (itemsA.len != itemsB.len) return false;
        for (0..itemsA.len) |i| {
            const a = itemsA.get(i);
            const b = itemsB.get(i);
            if (!std.meta.eql(a, b)) return false;
        } else return true;
    }

    /// Used by Formatter
    pub fn formatEntry(
        self: Self,
        formatter: anytype,
    ) !void {
        if (self.map.list.len == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        var buf: [1024]u8 = undefined;
        const ranges = self.map.list.items(.range);
        const descriptors = self.map.list.items(.descriptor);
        for (ranges, descriptors) |range, descriptor| {
            if (range[0] == range[1]) {
                try formatter.formatEntry(
                    []const u8,
                    std.fmt.bufPrint(
                        &buf,
                        "U+{X:0>4}={s}",
                        .{
                            range[0],
                            descriptor.family orelse "",
                        },
                    ) catch return error.OutOfMemory,
                );
            } else {
                try formatter.formatEntry(
                    []const u8,
                    std.fmt.bufPrint(
                        &buf,
                        "U+{X:0>4}-U+{X:0>4}={s}",
                        .{
                            range[0],
                            range[1],
                            descriptor.family orelse "",
                        },
                    ) catch return error.OutOfMemory,
                );
            }
        }
    }

    /// Parses the list of Unicode codepoint ranges. Valid syntax:
    ///
    ///   "" (empty returns null)
    ///   U+1234
    ///   U+1234-5678
    ///   U+1234,U+5678
    ///   U+1234-5678,U+5678
    ///   U+1234,U+5678-U+9ABC
    ///
    /// etc.
    const UnicodeRangeParser = struct {
        input: []const u8,
        i: usize = 0,

        pub fn next(self: *UnicodeRangeParser) !?[2]u21 {
            // Once we're EOF then we're done without an error.
            if (self.eof()) return null;

            // One codepoint no matter what
            const start = try self.parseCodepoint();
            if (self.eof()) return .{ start, start };

            // We're allowed to have any whitespace here
            self.consumeWhitespace();

            // Otherwise we expect either a range or a comma
            switch (self.input[self.i]) {
                // Comma means we have another codepoint but in a different
                // range so we return our current codepoint.
                ',' => {
                    self.advance();
                    self.consumeWhitespace();
                    if (self.eof()) return error.InvalidValue;
                    return .{ start, start };
                },

                // Hyphen means we have a range.
                '-' => {
                    self.advance();
                    self.consumeWhitespace();
                    if (self.eof()) return error.InvalidValue;
                    const end = try self.parseCodepoint();
                    self.consumeWhitespace();
                    if (!self.eof() and self.input[self.i] != ',') return error.InvalidValue;
                    self.advance();
                    self.consumeWhitespace();
                    if (start > end) return error.InvalidValue;
                    return .{ start, end };
                },

                else => return error.InvalidValue,
            }
        }

        fn consumeWhitespace(self: *UnicodeRangeParser) void {
            while (!self.eof()) {
                switch (self.input[self.i]) {
                    ' ', '\t' => self.advance(),
                    else => return,
                }
            }
        }

        fn parseCodepoint(self: *UnicodeRangeParser) !u21 {
            if (self.input[self.i] != 'U') return error.InvalidValue;
            self.advance();
            if (self.eof()) return error.InvalidValue;
            if (self.input[self.i] != '+') return error.InvalidValue;
            self.advance();
            if (self.eof()) return error.InvalidValue;

            const start_i = self.i;
            while (true) {
                const current = self.input[self.i];
                const is_hex = (current >= '0' and current <= '9') or
                    (current >= 'A' and current <= 'F') or
                    (current >= 'a' and current <= 'f');
                if (!is_hex) break;

                // Advance but break on EOF
                self.advance();
                if (self.eof()) break;
            }

            // If we didn't consume a single character, we have an error.
            if (start_i == self.i) return error.InvalidValue;

            return std.fmt.parseInt(u21, self.input[start_i..self.i], 16) catch
                return error.InvalidValue;
        }

        fn advance(self: *UnicodeRangeParser) void {
            self.i += 1;
        }

        fn eof(self: *const UnicodeRangeParser) bool {
            return self.i >= self.input.len;
        }
    };

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+ABCD=Comic Sans");
        try list.parseCLI(alloc, "U+0001 - U+0005=Verdana");
        try list.parseCLI(alloc, "U+0006-U+0009, U+ABCD=Courier");

        try testing.expectEqual(@as(usize, 4), list.map.list.len);
        {
            const entry = list.map.list.get(0);
            try testing.expectEqual([2]u21{ 0xABCD, 0xABCD }, entry.range);
            try testing.expectEqualStrings("Comic Sans", entry.descriptor.family.?);
        }
        {
            const entry = list.map.list.get(1);
            try testing.expectEqual([2]u21{ 1, 5 }, entry.range);
            try testing.expectEqualStrings("Verdana", entry.descriptor.family.?);
        }
        {
            const entry = list.map.list.get(2);
            try testing.expectEqual([2]u21{ 6, 9 }, entry.range);
            try testing.expectEqualStrings("Courier", entry.descriptor.family.?);
        }
        {
            const entry = list.map.list.get(3);
            try testing.expectEqual([2]u21{ 0xABCD, 0xABCD }, entry.range);
            try testing.expectEqualStrings("Courier", entry.descriptor.family.?);
        }
    }

    test "formatConfig single" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+ABCD=Comic Sans");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = U+ABCD=Comic Sans\n", buf.written());
    }

    test "formatConfig range" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+0001 - U+0005=Verdana");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = U+0001-U+0005=Verdana\n", buf.written());
    }

    test "formatConfig multiple" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+0006-U+0009, U+ABCD=Courier");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8,
            \\a = U+0006-U+0009=Courier
            \\a = U+ABCD=Courier
            \\
        , buf.written());
    }
};

/// See "clipboard-codepoint-map" for documentation.
pub const RepeatableClipboardCodepointMap = struct {
    const Self = @This();

    map: ClipboardCodepointMap = .{},

    pub fn parseCLI(self: *Self, alloc: Allocator, input_: ?[]const u8) !void {
        const input = input_ orelse return error.ValueRequired;
        const eql_idx = std.mem.indexOf(u8, input, "=") orelse return error.InvalidValue;
        const whitespace = " \t";
        const key = std.mem.trim(u8, input[0..eql_idx], whitespace);
        const value = std.mem.trim(u8, input[eql_idx + 1 ..], whitespace);

        // Parse the replacement value - either a codepoint or string
        const replacement: ClipboardCodepointMap.Replacement = if (std.mem.startsWith(u8, value, "U+")) blk: {
            // Parse as codepoint
            const cp_str = value[2..]; // Skip "U+"
            const cp = std.fmt.parseInt(u21, cp_str, 16) catch return error.InvalidValue;
            break :blk .{ .codepoint = cp };
        } else blk: {
            // Parse as UTF-8 string - validate it's valid UTF-8
            if (!std.unicode.utf8ValidateSlice(value)) return error.InvalidValue;
            const value_copy = try alloc.dupe(u8, value);
            break :blk .{ .string = value_copy };
        };

        var p: UnicodeRangeParser = .{ .input = key };
        while (try p.next()) |range| {
            try self.map.add(alloc, .{
                .range = range,
                .replacement = replacement,
            });
        }
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        return .{ .map = try self.map.clone(alloc) };
    }

    /// Compare if two of our value are equal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        const itemsA = self.map.list.slice();
        const itemsB = other.map.list.slice();
        if (itemsA.len != itemsB.len) return false;
        for (0..itemsA.len) |i| {
            const a = itemsA.get(i);
            const b = itemsB.get(i);
            if (!std.meta.eql(a.range, b.range)) return false;
            switch (a.replacement) {
                .codepoint => |cp_a| switch (b.replacement) {
                    .codepoint => |cp_b| if (cp_a != cp_b) return false,
                    .string => return false,
                },
                .string => |str_a| switch (b.replacement) {
                    .string => |str_b| if (!std.mem.eql(u8, str_a, str_b)) return false,
                    .codepoint => return false,
                },
            }
        }
        return true;
    }

    /// Used by Formatter
    pub fn formatEntry(
        self: Self,
        formatter: anytype,
    ) !void {
        if (self.map.list.len == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        var buf: [1024]u8 = undefined;
        var value_buf: [32]u8 = undefined;
        const ranges = self.map.list.items(.range);
        const replacements = self.map.list.items(.replacement);
        for (ranges, replacements) |range, replacement| {
            const value_str = switch (replacement) {
                .codepoint => |cp| try std.fmt.bufPrint(&value_buf, "U+{X:0>4}", .{cp}),
                .string => |s| s,
            };

            if (range[0] == range[1]) {
                try formatter.formatEntry(
                    []const u8,
                    std.fmt.bufPrint(
                        &buf,
                        "U+{X:0>4}={s}",
                        .{ range[0], value_str },
                    ) catch return error.OutOfMemory,
                );
            } else {
                try formatter.formatEntry(
                    []const u8,
                    std.fmt.bufPrint(
                        &buf,
                        "U+{X:0>4}-U+{X:0>4}={s}",
                        .{ range[0], range[1], value_str },
                    ) catch return error.OutOfMemory,
                );
            }
        }
    }

    /// Reuse the same UnicodeRangeParser from RepeatableCodepointMap
    const UnicodeRangeParser = RepeatableCodepointMap.UnicodeRangeParser;

    test "parseCLI codepoint replacement" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+2500=U+002D"); // box drawing → hyphen

        try testing.expectEqual(@as(usize, 1), list.map.list.len);
        const entry = list.map.list.get(0);
        try testing.expectEqual([2]u21{ 0x2500, 0x2500 }, entry.range);
        try testing.expect(entry.replacement == .codepoint);
        try testing.expectEqual(@as(u21, 0x002D), entry.replacement.codepoint);
    }

    test "parseCLI string replacement" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+03A3=SUM"); // Greek sigma → "SUM"

        try testing.expectEqual(@as(usize, 1), list.map.list.len);
        const entry = list.map.list.get(0);
        try testing.expectEqual([2]u21{ 0x03A3, 0x03A3 }, entry.range);
        try testing.expect(entry.replacement == .string);
        try testing.expectEqualStrings("SUM", entry.replacement.string);
    }

    test "parseCLI range replacement" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+2500-U+2503=|"); // box drawing range → pipe

        try testing.expectEqual(@as(usize, 1), list.map.list.len);
        const entry = list.map.list.get(0);
        try testing.expectEqual([2]u21{ 0x2500, 0x2503 }, entry.range);
        try testing.expect(entry.replacement == .string);
        try testing.expectEqualStrings("|", entry.replacement.string);
    }

    test "formatConfig codepoint" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+2500=U+002D");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = U+2500=U+002D\n", buf.written());
    }

    test "formatConfig string" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: Self = .{};
        try list.parseCLI(alloc, "U+03A3=SUM");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = U+03A3=SUM\n", buf.written());
    }
};

pub const FontStyle = union(enum) {
    const Self = @This();

    /// Use the default font style that font discovery finds.
    default: void,

    /// Disable this font style completely. This will fall back to using
    /// the regular font when this style is encountered.
    false: void,

    /// A specific named font style to use for this style.
    name: [:0]const u8,

    pub fn parseCLI(self: *Self, alloc: Allocator, input: ?[]const u8) !void {
        const value = input orelse return error.ValueRequired;

        if (std.mem.eql(u8, value, "default")) {
            self.* = .{ .default = {} };
            return;
        }

        if (std.mem.eql(u8, value, "false")) {
            self.* = .{ .false = {} };
            return;
        }

        const nameZ = try alloc.dupeZ(u8, value);
        self.* = .{ .name = nameZ };
    }

    /// Returns the string name value that can be used with a font
    /// descriptor.
    pub fn nameValue(self: Self) ?[:0]const u8 {
        return switch (self) {
            .default, .false => null,
            .name => self.name,
        };
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: Self, alloc: Allocator) Allocator.Error!Self {
        return switch (self) {
            .default, .false => self,
            .name => |v| .{ .name = try alloc.dupeZ(u8, v) },
        };
    }

    /// Used by Formatter
    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        switch (self) {
            .default, .false => try formatter.formatEntry(
                []const u8,
                @tagName(self),
            ),

            .name => |name| {
                try formatter.formatEntry([:0]const u8, name);
            },
        }
    }

    test "parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var p: Self = .{ .default = {} };
        try p.parseCLI(alloc, "default");
        try testing.expectEqual(Self{ .default = {} }, p);

        try p.parseCLI(alloc, "false");
        try testing.expectEqual(Self{ .false = {} }, p);

        try p.parseCLI(alloc, "bold");
        try testing.expectEqualStrings("bold", p.name);
    }

    test "formatConfig default" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var p: Self = .{ .default = {} };
        try p.parseCLI(alloc, "default");
        try p.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = default\n", buf.written());
    }

    test "formatConfig false" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var p: Self = .{ .default = {} };
        try p.parseCLI(alloc, "false");
        try p.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = false\n", buf.written());
    }

    test "formatConfig named" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var p: Self = .{ .default = {} };
        try p.parseCLI(alloc, "bold");
        try p.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = bold\n", buf.written());
    }
};

/// See `font-synthetic-style` for documentation.
pub const FontSyntheticStyle = packed struct {
    bold: bool = true,
    italic: bool = true,
    @"bold-italic": bool = true,
};

/// See "font-shaping-break" for documentation
pub const FontShapingBreak = packed struct {
    cursor: bool = true,
};

/// See "link" for documentation.
pub const RepeatableLink = struct {
    const Self = @This();

    links: std.ArrayList(inputpkg.Link) = .empty,

    pub fn parseCLI(self: *Self, alloc: Allocator, input_: ?[]const u8) !void {
        _ = self;
        _ = alloc;
        _ = input_;
        return error.NotImplemented;
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(
        self: *const Self,
        alloc: Allocator,
    ) Allocator.Error!Self {
        // Note: we don't do any errdefers below since the allocation
        // is expected to be arena allocated.

        var list = try std.ArrayListUnmanaged(inputpkg.Link).initCapacity(
            alloc,
            self.links.items.len,
        );
        for (self.links.items) |item| {
            const copy = try item.clone(alloc);
            list.appendAssumeCapacity(copy);
        }

        return .{ .links = list };
    }

    /// Compare if two of our value are requal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        const itemsA = self.links.items;
        const itemsB = other.links.items;
        if (itemsA.len != itemsB.len) return false;
        for (itemsA, itemsB) |*a, *b| {
            if (!a.equal(b)) return false;
        } else return true;
    }

    /// Used by Formatter
    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        // This currently can't be set so we don't format anything.
        _ = self;
        _ = formatter;
    }
};

/// Options for copy on select behavior.
pub const CopyOnSelect = enum {
    /// Disables copy on select entirely.
    false,

    /// Copy on select is enabled, but goes to the selection clipboard.
    /// This is not supported on platforms such as macOS. This is the default.
    true,

    /// Copy on select is enabled and goes to both the system clipboard
    /// and the selection clipboard (for Linux).
    clipboard,
};

/// Options for right-click actions.
pub const RightClickAction = enum {
    /// No action is taken on right-click.
    ignore,

    /// Pastes from the system clipboard.
    paste,

    /// Copies the selected text to the system clipboard.
    copy,

    /// Copies the selected text to the system clipboard and
    /// pastes the clipboard if no text is selected.
    @"copy-or-paste",

    /// Shows a context menu with options.
    @"context-menu",
};

/// Options for middle-click actions.
pub const MiddleClickAction = enum {
    /// Paste from the selection/standard clipboard per `copy-on-select`.
    @"primary-paste",

    /// No action is taken on middle click.
    ignore,
};

/// Shell integration values
pub const ShellIntegration = enum {
    none,
    detect,
    bash,
    elvish,
    fish,
    nushell,
    zsh,
};

/// Shell integration features
pub const ShellIntegrationFeatures = packed struct {
    cursor: bool = true,
    sudo: bool = false,
    title: bool = true,
    @"ssh-env": bool = false,
    @"ssh-terminfo": bool = false,
    path: bool = true,
};

pub const SplitPreserveZoom = packed struct {
    navigation: bool = false,
};

pub const RepeatableCommand = struct {
    const Self = @This();

    value: std.ArrayListUnmanaged(inputpkg.Command) = .empty,
    value_c: std.ArrayListUnmanaged(inputpkg.Command.C) = .empty,

    /// ghostty_config_command_list_s
    pub const C = extern struct {
        commands: [*]inputpkg.Command.C,
        len: usize,
    };

    pub fn cval(self: *const Self) C {
        return .{
            .commands = self.value_c.items.ptr,
            .len = self.value_c.items.len,
        };
    }

    pub fn init(self: *Self, alloc: Allocator) !void {
        self.value = .empty;
        self.value_c = .empty;
        errdefer {
            self.value.deinit(alloc);
            self.value_c.deinit(alloc);
        }
        try self.value.ensureUnusedCapacity(alloc, inputpkg.command.defaults.len);
        try self.value_c.ensureUnusedCapacity(alloc, inputpkg.command.defaults.len);
        for (inputpkg.command.defaults) |cmd| {
            // Translation is currently a GTK-only feature. In particular,
            // translating these shared strings for the embedded runtime gives
            // the macOS app a localized command palette in an otherwise
            // unlocalized UI.
            const localized = if (comptime build_config.app_runtime == .gtk)
                cmd.translated()
            else
                cmd;
            self.value.appendAssumeCapacity(localized);
            self.value_c.appendAssumeCapacity(try localized.cval(alloc));
        }
    }

    pub fn parseCLI(
        self: *Self,
        alloc: Allocator,
        input_: ?[]const u8,
    ) !void {
        // Unset or empty input clears the list
        const input = input_ orelse "";
        if (input.len == 0) {
            log.info("config has 'command-palette-entry =', using default entries", .{});
            try self.init(alloc);
            return;
        }

        if (std.mem.eql(u8, input, "clear")) {
            log.info("config has 'command-palette-entry = clear', all command entries cleared", .{});
            self.value.clearRetainingCapacity();
            self.value_c.clearRetainingCapacity();
            return;
        }

        // Reserve space in our lists
        try self.value.ensureUnusedCapacity(alloc, 1);
        try self.value_c.ensureUnusedCapacity(alloc, 1);

        const cmd = try cli.args.parseAutoStruct(
            inputpkg.Command,
            alloc,
            input,
            null,
        );
        const cmd_c = try cmd.cval(alloc);
        self.value.appendAssumeCapacity(cmd);
        self.value_c.appendAssumeCapacity(cmd_c);
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        const value = try self.value.clone(alloc);
        for (value.items) |*item| {
            item.* = try item.clone(alloc);
        }

        return .{
            .value = value,
            .value_c = try self.value_c.clone(alloc),
        };
    }

    /// Compare if two of our value are equal. Required by Config.
    pub fn equal(self: RepeatableCommand, other: RepeatableCommand) bool {
        if (self.value.items.len != other.value.items.len) return false;
        for (self.value.items, other.value.items) |a, b| {
            if (!a.equal(b)) return false;
        }

        return true;
    }

    /// Used by Formatter
    pub fn formatEntry(
        self: RepeatableCommand,
        formatter: formatterpkg.EntryFormatter,
    ) !void {
        if (self.value.items.len == 0) {
            try formatter.formatEntry(void, {});
            return;
        }

        for (self.value.items) |item| {
            var buf: [4096]u8 = undefined;
            var writer: std.Io.Writer = .fixed(&buf);

            writer.print(
                "title:\"{f}\"",
                .{std.zig.fmtString(item.title)},
            ) catch return error.OutOfMemory;

            if (item.description.len > 0) {
                writer.print(
                    ",description:\"{f}\"",
                    .{std.zig.fmtString(item.description)},
                ) catch return error.OutOfMemory;
            }

            writer.print(",action:\"{f}\"", .{item.action}) catch return error.OutOfMemory;

            try formatter.formatEntry([]const u8, writer.buffered());
        }
    }

    test "RepeatableCommand parseCLI" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: RepeatableCommand = .{};
        try list.parseCLI(alloc, "title:Foo,action:ignore");
        try list.parseCLI(alloc, "title:Bar,description:bobr,action:text:ale bydle");
        try list.parseCLI(alloc, "title:Quux,description:boo,action:increase_font_size:2.5");
        try list.parseCLI(alloc, "title:Baz,description:Raspberry Pie,action:set_font_size:3.14");

        try testing.expectEqual(@as(usize, 4), list.value.items.len);

        try testing.expectEqual(inputpkg.Binding.Action.ignore, list.value.items[0].action);
        try testing.expectEqualStrings("Foo", list.value.items[0].title);

        try testing.expect(list.value.items[1].action == .text);
        try testing.expectEqualStrings("ale bydle", list.value.items[1].action.text);
        try testing.expectEqualStrings("Bar", list.value.items[1].title);
        try testing.expectEqualStrings("bobr", list.value.items[1].description);

        try testing.expectEqual(
            inputpkg.Binding.Action{ .increase_font_size = 2.5 },
            list.value.items[2].action,
        );
        try testing.expectEqualStrings("Quux", list.value.items[2].title);
        try testing.expectEqualStrings("boo", list.value.items[2].description);

        try testing.expectEqual(
            inputpkg.Binding.Action{ .set_font_size = 3.14 },
            list.value.items[3].action,
        );
        try testing.expectEqualStrings("Baz", list.value.items[3].title);
        try testing.expectEqualStrings("Raspberry Pie", list.value.items[3].description);

        try list.parseCLI(alloc, "clear");
        try testing.expectEqual(@as(usize, 0), list.value.items.len);

        try list.parseCLI(alloc, "");
        try testing.expectEqual(inputpkg.command.defaults.len, list.value.items.len);
    }

    test "RepeatableCommand formatConfig empty" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var list: RepeatableCommand = .{};
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = \n", buf.written());
    }

    test "RepeatableCommand formatConfig single item" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: RepeatableCommand = .{};
        try list.parseCLI(alloc, "title:Bobr, action:text:Bober");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = title:\"Bobr\",action:\"text:Bober\"\n", buf.written());
    }

    test "RepeatableCommand formatConfig multiple items" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: RepeatableCommand = .{};
        try list.parseCLI(alloc, "title:Bobr, action:text:kurwa");
        try list.parseCLI(alloc, "title:Ja,   description: pierdole,  action:text:jakie bydle");
        try list.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
        try std.testing.expectEqualSlices(u8, "a = title:\"Bobr\",action:\"text:kurwa\"\na = title:\"Ja\",description:\"pierdole\",action:\"text:jakie bydle\"\n", buf.written());
    }

    test "RepeatableCommand parseCLI commas" {
        const testing = std.testing;

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        {
            var list: RepeatableCommand = .{};
            try list.parseCLI(alloc, "title:\"Bo,br\",action:\"text:kur,wa\"");
            try testing.expectEqual(@as(usize, 1), list.value.items.len);

            const item = list.value.items[0];
            try testing.expectEqualStrings("Bo,br", item.title);
            try testing.expectEqualStrings("", item.description);
            try testing.expect(item.action == .text);
            try testing.expectEqualStrings("kur,wa", item.action.text);
        }
        {
            var list: RepeatableCommand = .{};
            try list.parseCLI(alloc, "title:\"Bo,br\",description:\"abc,def\",action:text:kurwa");
            try testing.expectEqual(@as(usize, 1), list.value.items.len);

            const item = list.value.items[0];
            try testing.expectEqualStrings("Bo,br", item.title);
            try testing.expectEqualStrings("abc,def", item.description);
            try testing.expect(item.action == .text);
            try testing.expectEqualStrings("kurwa", item.action.text);
        }
    }

    test "RepeatableCommand cval" {
        const testing = std.testing;

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: RepeatableCommand = .{};
        try list.parseCLI(alloc, "title:Foo,action:ignore");
        try list.parseCLI(alloc, "title:Bar,description:bobr,action:text:ale bydle");

        try testing.expectEqual(@as(usize, 2), list.value.items.len);
        try testing.expectEqual(@as(usize, 2), list.value_c.items.len);

        const cv = list.cval();
        try testing.expectEqual(@as(usize, 2), cv.len);

        // First entry
        try testing.expectEqualStrings("Foo", std.mem.sliceTo(cv.commands[0].title, 0));
        try testing.expectEqualStrings("ignore", std.mem.sliceTo(cv.commands[0].action_key, 0));
        try testing.expectEqualStrings("ignore", std.mem.sliceTo(cv.commands[0].action, 0));

        // Second entry
        try testing.expectEqualStrings("Bar", std.mem.sliceTo(cv.commands[1].title, 0));
        try testing.expectEqualStrings("bobr", std.mem.sliceTo(cv.commands[1].description, 0));
        try testing.expectEqualStrings("text", std.mem.sliceTo(cv.commands[1].action_key, 0));
        try testing.expectEqualStrings("text:ale bydle", std.mem.sliceTo(cv.commands[1].action, 0));
    }

    test "RepeatableCommand cval cleared" {
        const testing = std.testing;

        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        var list: RepeatableCommand = .{};
        try list.parseCLI(alloc, "title:Foo,action:ignore");
        try testing.expectEqual(@as(usize, 1), list.cval().len);

        try list.parseCLI(alloc, "clear");
        try testing.expectEqual(@as(usize, 0), list.cval().len);
    }
};

/// OSC 4, 10, 11, and 12 default color reporting format.
pub const OSCColorReportFormat = enum {
    none,
    @"8-bit",
    @"16-bit",
};

/// The default window theme.
pub const WindowTheme = enum {
    auto,
    system,
    light,
    dark,
    ghostty,
};

/// See window-colorspace
pub const WindowColorspace = enum {
    srgb,
    @"display-p3",
};

/// See macos-window-buttons
pub const MacWindowButtons = enum {
    visible,
    hidden,
};

/// See macos-titlebar-style
pub const MacTitlebarStyle = enum {
    native,
    transparent,
    tabs,
    hidden,
};

/// See macos-titlebar-proxy-icon
pub const MacTitlebarProxyIcon = enum {
    visible,
    hidden,
};

/// See macos-hidden
pub const MacHidden = enum {
    never,
    always,
};

/// See macos-icon
///
/// Note: future versions of Ghostty can support a custom icon with
/// path by changing this to a tagged union, which doesn't change our
/// format at all.
pub const MacAppIcon = enum {
    official,
    blueprint,
    chalkboard,
    microchip,
    glass,
    holographic,
    paper,
    retro,
    xray,
    custom,
    @"custom-style",
};

/// See macos-icon-frame
pub const MacAppIconFrame = enum {
    aluminum,
    beige,
    plastic,
    chrome,
};

/// See macos-shortcuts
pub const MacShortcuts = enum {
    allow,
    deny,
    ask,
};

/// See gtk-single-instance
pub const GtkSingleInstance = enum {
    false,
    true,
    detect,

    pub const default: GtkSingleInstance = .detect;
};

/// See gtk-tabs-location
pub const GtkTabsLocation = enum {
    top,
    bottom,
};

/// See gtk-toolbar-style
pub const GtkToolbarStyle = enum {
    flat,
    raised,
    @"raised-border",
};

/// See gtk-titlebar-style
pub const GtkTitlebarStyle = enum(c_int) {
    native,
    tabs,

    pub const getGObjectType = switch (build_config.app_runtime) {
        .gtk => @import("gobject").ext.defineEnum(
            GtkTitlebarStyle,
            .{ .name = "GhosttyGtkTitlebarStyle" },
        ),

        .none => void,
    };
};

/// See app-notifications
pub const AppNotifications = packed struct {
    @"clipboard-copy": bool = true,
    @"config-reload": bool = true,
};

/// See bell-features
pub const BellFeatures = packed struct {
    system: bool = false,
    audio: bool = false,
    attention: bool = true,
    title: bool = true,
    border: bool = false,
};

/// See mouse-shift-capture
pub const MouseShiftCapture = enum {
    false,
    true,
    always,
    never,
};

/// See mouse-scroll-multiplier
pub const MouseScrollMultiplier = struct {
    const Self = @This();

    precision: f64 = 1,
    discrete: f64 = 3,

    pub const default: MouseScrollMultiplier = .{};

    pub fn parseCLI(self: *Self, alloc: Allocator, input_: ?[]const u8) !void {
        const input = input_ orelse return error.ValueRequired;
        self.* = cli.args.parseAutoStruct(
            MouseScrollMultiplier,
            alloc,
            input,
            self.*,
        ) catch |err| switch (err) {
            error.InvalidValue => bare: {
                const v = std.fmt.parseFloat(
                    f64,
                    input,
                ) catch return error.InvalidValue;
                break :bare .{
                    .precision = v,
                    .discrete = v,
                };
            },
            else => return err,
        };
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Self, alloc: Allocator) Allocator.Error!Self {
        _ = alloc;
        return self.*;
    }

    /// Compare if two of our value are equal. Required by Config.
    pub fn equal(self: Self, other: Self) bool {
        return self.precision == other.precision and self.discrete == other.discrete;
    }

    /// Used by Formatter
    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        var buf: [4096]u8 = undefined;
        var writer: std.Io.Writer = .fixed(&buf);
        writer.print(
            "precision:{d},discrete:{d}",
            .{ self.precision, self.discrete },
        ) catch return error.OutOfMemory;
        try formatter.formatEntry([]const u8, writer.buffered());
    }

    test "parse" {
        const testing = std.testing;
        const alloc = testing.allocator;
        const epsilon = 0.00001;

        var args: Self = .{ .precision = 0.1, .discrete = 3 };
        try args.parseCLI(alloc, "3");
        try testing.expectApproxEqAbs(3, args.precision, epsilon);
        try testing.expectApproxEqAbs(3, args.discrete, epsilon);

        args = .{ .precision = 0.1, .discrete = 3 };
        try args.parseCLI(alloc, "precision:1");
        try testing.expectApproxEqAbs(1, args.precision, epsilon);
        try testing.expectApproxEqAbs(3, args.discrete, epsilon);

        args = .{ .precision = 0.1, .discrete = 3 };
        try args.parseCLI(alloc, "discrete:5");
        try testing.expectApproxEqAbs(0.1, args.precision, epsilon);
        try testing.expectApproxEqAbs(5, args.discrete, epsilon);

        args = .{ .precision = 0.1, .discrete = 3 };
        try args.parseCLI(alloc, "precision:3,discrete:7");
        try testing.expectApproxEqAbs(3, args.precision, epsilon);
        try testing.expectApproxEqAbs(7, args.discrete, epsilon);

        args = .{ .precision = 0.1, .discrete = 3 };
        try args.parseCLI(alloc, "discrete:8,precision:6");
        try testing.expectApproxEqAbs(6, args.precision, epsilon);
        try testing.expectApproxEqAbs(8, args.discrete, epsilon);

        args = .default;
        try testing.expectError(error.InvalidValue, args.parseCLI(alloc, "foo:1"));
        try testing.expectError(error.InvalidValue, args.parseCLI(alloc, "precision:bar"));
        try testing.expectError(error.InvalidValue, args.parseCLI(alloc, "precision:1,discrete:3,foo:5"));
        try testing.expectError(error.InvalidValue, args.parseCLI(alloc, "precision:1,,discrete:3"));
        try testing.expectError(error.InvalidValue, args.parseCLI(alloc, ",precision:1,discrete:3"));
    }

    test "format entry MouseScrollMultiplier" {
        const testing = std.testing;
        var buf: std.Io.Writer.Allocating = .init(testing.allocator);
        defer buf.deinit();

        var args: Self = .{ .precision = 1.5, .discrete = 2.5 };
        try args.formatEntry(formatterpkg.entryFormatter("mouse-scroll-multiplier", &buf.writer));
        try testing.expectEqualSlices(u8, "mouse-scroll-multiplier = precision:1.5,discrete:2.5\n", buf.written());
    }
};

/// How to treat requests to write to or read from the clipboard
pub const ClipboardAccess = enum {
    allow,
    deny,
    ask,
};

/// See window-save-state
pub const WindowSaveState = enum {
    default,
    never,
    always,
};

/// See window-new-tab-position
pub const WindowNewTabPosition = enum {
    current,
    end,
};

/// See macos-dock-drop-behavior
pub const MacOSDockDropBehavior = enum {
    @"new-tab",
    @"new-window",
};

/// See window-show-tab-bar
pub const WindowShowTabBar = enum {
    always,
    auto,
    never,
};

/// See drag-handle
pub const DragHandle = enum {
    always,
    auto,
    never,
};

/// See resize-overlay
pub const ResizeOverlay = enum {
    always,
    never,
    @"after-first",
};

/// See resize-overlay-position
pub const ResizeOverlayPosition = enum {
    center,
    @"top-left",
    @"top-center",
    @"top-right",
    @"bottom-left",
    @"bottom-center",
    @"bottom-right",
};

/// See quick-terminal-position
pub const QuickTerminalPosition = enum {
    top,
    bottom,
    left,
    right,
    center,
};

/// See quick-terminal-layer
pub const QuickTerminalLayer = enum {
    overlay,
    top,
    bottom,
    background,
};

/// See quick-terminal-size
pub const QuickTerminalSize = struct {
    primary: ?Size = null,
    secondary: ?Size = null,

    pub const Size = union(enum) {
        percentage: f32,
        pixels: u32,

        pub fn toPixels(self: Size, parent_dimensions: u32) u32 {
            switch (self) {
                .percentage => |v| {
                    const dim: f32 = @floatFromInt(parent_dimensions);
                    return @intFromFloat(v / 100.0 * dim);
                },
                .pixels => |v| return v,
            }
        }

        pub fn parse(input: []const u8) !Size {
            if (input.len == 0) return error.ValueRequired;

            if (std.mem.endsWith(u8, input, "px")) {
                return .{
                    .pixels = std.fmt.parseInt(
                        u32,
                        input[0 .. input.len - "px".len],
                        10,
                    ) catch return error.InvalidValue,
                };
            }

            if (std.mem.endsWith(u8, input, "%")) {
                const percentage = std.fmt.parseFloat(
                    f32,
                    input[0 .. input.len - "%".len],
                ) catch return error.InvalidValue;

                if (percentage < 0) return error.InvalidValue;
                return .{ .percentage = percentage };
            }

            return error.MissingUnit;
        }

        fn format(self: Size, writer: *std.Io.Writer) !void {
            switch (self) {
                .percentage => |v| try writer.print("{d}%", .{v}),
                .pixels => |v| try writer.print("{}px", .{v}),
            }
        }
    };

    pub const Dimensions = struct {
        width: u32,
        height: u32,
    };

    /// C API structure for QuickTerminalSize
    pub const C = extern struct {
        primary: C.Size,
        secondary: C.Size,

        pub const Size = extern struct {
            tag: Tag,
            value: Value,

            /// c_int because it needs to be extern compatible
            pub const Tag = enum(c_int) { none, percentage, pixels };

            pub const Value = extern union {
                percentage: f32,
                pixels: u32,
            };

            pub const none: C.Size = .{ .tag = .none, .value = undefined };

            pub fn percentage(v: f32) C.Size {
                return .{
                    .tag = .percentage,
                    .value = .{ .percentage = v },
                };
            }

            pub fn pixels(v: u32) C.Size {
                return .{
                    .tag = .pixels,
                    .value = .{ .pixels = v },
                };
            }
        };
    };

    pub fn cval(self: QuickTerminalSize) C {
        return .{
            .primary = if (self.primary) |p| switch (p) {
                .percentage => |v| .percentage(v),
                .pixels => |v| .pixels(v),
            } else .none,
            .secondary = if (self.secondary) |s| switch (s) {
                .percentage => |v| .percentage(v),
                .pixels => |v| .pixels(v),
            } else .none,
        };
    }

    pub fn calculate(
        self: QuickTerminalSize,
        position: QuickTerminalPosition,
        dims: Dimensions,
    ) Dimensions {
        switch (position) {
            .left, .right => return .{
                .width = if (self.primary) |v| v.toPixels(dims.width) else 400,
                .height = if (self.secondary) |v| v.toPixels(dims.height) else dims.height,
            },
            .top, .bottom => return .{
                .width = if (self.secondary) |v| v.toPixels(dims.width) else dims.width,
                .height = if (self.primary) |v| v.toPixels(dims.height) else 400,
            },
            .center => if (dims.width >= dims.height) {
                return .{
                    .width = if (self.primary) |v| v.toPixels(dims.width) else 800,
                    .height = if (self.secondary) |v| v.toPixels(dims.height) else 400,
                };
            } else {
                return .{
                    .width = if (self.secondary) |v| v.toPixels(dims.width) else 400,
                    .height = if (self.primary) |v| v.toPixels(dims.height) else 800,
                };
            },
        }
    }

    pub fn parseCLI(self: *QuickTerminalSize, input: ?[]const u8) !void {
        const input_ = input orelse return error.ValueRequired;
        var it = std.mem.splitScalar(u8, input_, ',');

        const primary = std.mem.trim(
            u8,
            it.next() orelse return error.ValueRequired,
            cli.args.whitespace,
        );
        self.primary = try .parse(primary);

        self.secondary = secondary: {
            const secondary = std.mem.trim(
                u8,
                it.next() orelse break :secondary null,
                cli.args.whitespace,
            );
            break :secondary try .parse(secondary);
        };

        if (it.next()) |_| return error.TooManyArguments;
    }

    pub fn clone(self: *const QuickTerminalSize, _: Allocator) Allocator.Error!QuickTerminalSize {
        return .{
            .primary = self.primary,
            .secondary = self.secondary,
        };
    }

    pub fn formatEntry(self: QuickTerminalSize, formatter: formatterpkg.EntryFormatter) !void {
        const primary = self.primary orelse return;

        var buf: [4096]u8 = undefined;
        var writer: std.Io.Writer = .fixed(&buf);

        primary.format(&writer) catch return error.OutOfMemory;
        if (self.secondary) |secondary| {
            writer.writeByte(',') catch return error.OutOfMemory;
            secondary.format(&writer) catch return error.OutOfMemory;
        }

        try formatter.formatEntry([]const u8, writer.buffered());
    }

    test "parse QuickTerminalSize" {
        const testing = std.testing;
        var v: QuickTerminalSize = undefined;

        try v.parseCLI("50%");
        try testing.expectEqual(50, v.primary.?.percentage);
        try testing.expectEqual(null, v.secondary);

        try v.parseCLI("200px");
        try testing.expectEqual(200, v.primary.?.pixels);
        try testing.expectEqual(null, v.secondary);

        try v.parseCLI("50%,200px");
        try testing.expectEqual(50, v.primary.?.percentage);
        try testing.expectEqual(200, v.secondary.?.pixels);

        try testing.expectError(error.ValueRequired, v.parseCLI(null));
        try testing.expectError(error.ValueRequired, v.parseCLI(""));
        try testing.expectError(error.ValueRequired, v.parseCLI("69px,"));
        try testing.expectError(error.TooManyArguments, v.parseCLI("69px,42%,69px"));

        try testing.expectError(error.MissingUnit, v.parseCLI("420"));
        try testing.expectError(error.MissingUnit, v.parseCLI("bobr"));
        try testing.expectError(error.InvalidValue, v.parseCLI("bobr%"));
        try testing.expectError(error.InvalidValue, v.parseCLI("-32%"));
        try testing.expectError(error.InvalidValue, v.parseCLI("-69px"));
    }
    test "calculate QuickTerminalSize" {
        const testing = std.testing;
        const dims_landscape: Dimensions = .{ .width = 2560, .height = 1600 };
        const dims_portrait: Dimensions = .{ .width = 1600, .height = 2560 };

        {
            const size: QuickTerminalSize = .{};
            try testing.expectEqual(
                Dimensions{ .width = 2560, .height = 400 },
                size.calculate(.top, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 400, .height = 1600 },
                size.calculate(.left, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 800, .height = 400 },
                size.calculate(.center, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 400, .height = 800 },
                size.calculate(.center, dims_portrait),
            );
        }
        {
            const size: QuickTerminalSize = .{ .primary = .{ .percentage = 20 } };
            try testing.expectEqual(
                Dimensions{ .width = 2560, .height = 320 },
                size.calculate(.top, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 512, .height = 1600 },
                size.calculate(.left, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 512, .height = 400 },
                size.calculate(.center, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 400, .height = 512 },
                size.calculate(.center, dims_portrait),
            );
        }
        {
            const size: QuickTerminalSize = .{ .primary = .{ .pixels = 600 } };
            try testing.expectEqual(
                Dimensions{ .width = 2560, .height = 600 },
                size.calculate(.top, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 600, .height = 1600 },
                size.calculate(.left, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 600, .height = 400 },
                size.calculate(.center, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 400, .height = 600 },
                size.calculate(.center, dims_portrait),
            );
        }
        {
            const size: QuickTerminalSize = .{
                .primary = .{ .percentage = 69 },
                .secondary = .{ .pixels = 420 },
            };
            try testing.expectEqual(
                Dimensions{ .width = 420, .height = 1104 },
                size.calculate(.top, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 1766, .height = 420 },
                size.calculate(.left, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 1766, .height = 420 },
                size.calculate(.center, dims_landscape),
            );
            try testing.expectEqual(
                Dimensions{ .width = 420, .height = 1766 },
                size.calculate(.center, dims_portrait),
            );
        }
    }
};

/// See quick-terminal-screen
pub const QuickTerminalScreen = enum {
    main,
    mouse,
    @"macos-menu-bar",
};

// See quick-terminal-space-behavior
pub const QuickTerminalSpaceBehavior = enum {
    remain,
    move,
};

/// See quick-terminal-keyboard-interactivity
pub const QuickTerminalKeyboardInteractivity = enum {
    none,
    @"on-demand",
    exclusive,
};

/// See grapheme-width-method
pub const GraphemeWidthMethod = enum {
    legacy,
    unicode,
};

/// See alpha-blending
pub const AlphaBlending = enum {
    native,
    linear,
    @"linear-corrected",

    pub fn isLinear(self: AlphaBlending) bool {
        return switch (self) {
            .native => false,
            .linear, .@"linear-corrected" => true,
        };
    }
};

/// See background-image-position
pub const BackgroundImagePosition = enum {
    @"top-left",
    @"top-center",
    @"top-right",
    @"center-left",
    @"center-center",
    @"center-right",
    @"bottom-left",
    @"bottom-center",
    @"bottom-right",
    center,
};

/// See background-image-fit
pub const BackgroundImageFit = enum {
    contain,
    cover,
    stretch,
    none,
};

/// See freetype-load-flag
pub const FreetypeLoadFlags = packed struct {
    // The defaults here at the time of writing this match the defaults
    // for Freetype itself. Ghostty hasn't made any opinionated changes
    // to these defaults. (Strictly speaking, `light` isn't FreeType's
    // own default, but appears to be the effective default with most
    // Fontconfig-aware software using FreeType, so until Ghostty
    // implements Fontconfig support we default to `light`.)
    hinting: bool = true,
    @"force-autohint": bool = false,
    monochrome: bool = false,
    autohint: bool = true,
    light: bool = true,
};

/// See linux-cgroup
pub const LinuxCgroup = enum {
    never,
    always,
    @"single-instance",
};

/// See async-backend
pub const AsyncBackend = enum {
    auto,
    epoll,
    io_uring,
};

/// See auto-updates
pub const AutoUpdate = enum {
    off,
    check,
    download,
};

/// See background-blur
pub const BackgroundBlur = union(enum) {
    false,
    true,
    @"macos-glass-regular",
    @"macos-glass-clear",
    radius: u8,

    pub fn parseCLI(self: *BackgroundBlur, input: ?[]const u8) !void {
        const input_ = input orelse {
            // Emulate behavior for bools
            self.* = .true;
            return;
        };

        // Try to parse normal bools
        if (cli.args.parseBool(input_)) |b| {
            self.* = if (b) .true else .false;
            return;
        } else |_| {}

        // Try to parse enums
        if (std.meta.stringToEnum(
            std.meta.Tag(BackgroundBlur),
            input_,
        )) |v| switch (v) {
            inline else => |tag| tag: {
                // We can only parse void types
                const info = std.meta.fieldInfo(BackgroundBlur, tag);
                if (info.type != void) break :tag;
                self.* = @unionInit(
                    BackgroundBlur,
                    @tagName(tag),
                    {},
                );
                return;
            },
        };

        self.* = .{ .radius = std.fmt.parseInt(
            u8,
            input_,
            0,
        ) catch return error.InvalidValue };
    }

    pub fn enabled(self: BackgroundBlur) bool {
        return switch (self) {
            .false => false,
            .true => true,
            .radius => |v| v > 0,

            // We treat these as true because they both imply some blur!
            // This has the effect of making the standard blur happen on
            // Linux.
            .@"macos-glass-regular", .@"macos-glass-clear" => true,
        };
    }

    pub fn cval(self: BackgroundBlur) i16 {
        return switch (self) {
            .false => 0,
            .true => 20,
            .radius => |v| v,
            // I hate sentinel values like this but this is only for
            // our macOS application currently. We can switch to a proper
            // tagged union if we ever need to.
            .@"macos-glass-regular" => -1,
            .@"macos-glass-clear" => -2,
        };
    }

    pub fn formatEntry(
        self: BackgroundBlur,
        formatter: anytype,
    ) !void {
        switch (self) {
            .false => try formatter.formatEntry(bool, false),
            .true => try formatter.formatEntry(bool, true),
            .radius => |v| try formatter.formatEntry(u8, v),
            .@"macos-glass-regular" => try formatter.formatEntry([]const u8, "macos-glass-regular"),
            .@"macos-glass-clear" => try formatter.formatEntry([]const u8, "macos-glass-clear"),
        }
    }

    test "parse BackgroundBlur" {
        const testing = std.testing;
        var v: BackgroundBlur = undefined;

        try v.parseCLI(null);
        try testing.expectEqual(.true, v);

        try v.parseCLI("true");
        try testing.expectEqual(.true, v);

        try v.parseCLI("false");
        try testing.expectEqual(.false, v);

        try v.parseCLI("42");
        try testing.expectEqual(42, v.radius);

        try v.parseCLI("macos-glass-regular");
        try testing.expectEqual(.@"macos-glass-regular", v);

        try v.parseCLI("macos-glass-clear");
        try testing.expectEqual(.@"macos-glass-clear", v);

        try testing.expectError(error.InvalidValue, v.parseCLI(""));
        try testing.expectError(error.InvalidValue, v.parseCLI("aaaa"));
        try testing.expectError(error.InvalidValue, v.parseCLI("420"));
    }
};

/// See window-decoration
pub const WindowDecoration = enum(c_int) {
    auto,
    client,
    server,
    none,

    /// Make this a valid gobject if we're in a GTK environment.
    pub const getGObjectType = switch (build_config.app_runtime) {
        .gtk => @import("gobject").ext.defineEnum(
            WindowDecoration,
            .{ .name = "GhosttyConfigWindowDecoration" },
        ),

        .none => void,
    };

    pub fn parseCLI(input_: ?[]const u8) !WindowDecoration {
        const input = input_ orelse return .auto;

        return if (cli.args.parseBool(input)) |b|
            if (b) .auto else .none
        else |_| if (std.meta.stringToEnum(WindowDecoration, input)) |v|
            v
        else
            error.InvalidValue;
    }

    test "parse WindowDecoration" {
        const testing = std.testing;

        {
            const v = try WindowDecoration.parseCLI(null);
            try testing.expectEqual(WindowDecoration.auto, v);
        }
        {
            const v = try WindowDecoration.parseCLI("true");
            try testing.expectEqual(WindowDecoration.auto, v);
        }
        {
            const v = try WindowDecoration.parseCLI("false");
            try testing.expectEqual(WindowDecoration.none, v);
        }
        {
            const v = try WindowDecoration.parseCLI("server");
            try testing.expectEqual(WindowDecoration.server, v);
        }
        {
            const v = try WindowDecoration.parseCLI("client");
            try testing.expectEqual(WindowDecoration.client, v);
        }
        {
            const v = try WindowDecoration.parseCLI("auto");
            try testing.expectEqual(WindowDecoration.auto, v);
        }
        {
            const v = try WindowDecoration.parseCLI("none");
            try testing.expectEqual(WindowDecoration.none, v);
        }
        {
            try testing.expectError(error.InvalidValue, WindowDecoration.parseCLI(""));
            try testing.expectError(error.InvalidValue, WindowDecoration.parseCLI("aaaa"));
        }
    }
};

/// See theme
pub const Theme = struct {
    light: []const u8,
    dark: []const u8,

    pub fn parseCLI(self: *Theme, alloc: Allocator, input_: ?[]const u8) !void {
        const input = input_ orelse return error.ValueRequired;
        if (input.len == 0) return error.ValueRequired;

        // If there is a comma, equal sign, or colon, then we assume that
        // we're parsing a light/dark mode theme pair. Note that "=" isn't
        // actually valid for setting a light/dark mode pair but I anticipate
        // it'll be a common typo.
        //
        // On Windows, a colon at index 1 is a drive letter (e.g. C:\...)
        // and should not trigger light/dark pair parsing.
        const has_colon = if (comptime builtin.os.tag == .windows)
            if (std.mem.indexOf(u8, input, ":")) |idx| idx != 1 else false
        else
            std.mem.indexOf(u8, input, ":") != null;
        if (std.mem.indexOf(u8, input, ",") != null or
            std.mem.indexOf(u8, input, "=") != null or
            has_colon)
        {
            self.* = try cli.args.parseAutoStruct(
                Theme,
                alloc,
                input,
                null,
            );
            return;
        }

        // Trim our value
        const trimmed = std.mem.trim(u8, input, cli.args.whitespace);

        // Set the value to the specified value directly.
        self.* = .{
            .light = try alloc.dupeZ(u8, trimmed),
            .dark = self.light,
        };
    }

    /// Deep copy of the struct. Required by Config.
    pub fn clone(self: *const Theme, alloc: Allocator) Allocator.Error!Theme {
        return .{
            .light = try alloc.dupeZ(u8, self.light),
            .dark = try alloc.dupeZ(u8, self.dark),
        };
    }

    /// Used by Formatter
    pub fn formatEntry(
        self: Theme,
        formatter: anytype,
    ) !void {
        var buf: [4096]u8 = undefined;
        if (std.mem.eql(u8, self.light, self.dark)) {
            try formatter.formatEntry([]const u8, self.light);
            return;
        }

        const str = std.fmt.bufPrint(&buf, "light:{s},dark:{s}", .{
            self.light,
            self.dark,
        }) catch return error.OutOfMemory;
        try formatter.formatEntry([]const u8, str);
    }

    test "parse Theme" {
        const testing = std.testing;
        var arena = ArenaAllocator.init(testing.allocator);
        defer arena.deinit();
        const alloc = arena.allocator();

        // Single
        {
            var v: Theme = undefined;
            try v.parseCLI(alloc, "foo");
            try testing.expectEqualStrings("foo", v.light);
            try testing.expectEqualStrings("foo", v.dark);
        }

        // Single whitespace
        {
            var v: Theme = undefined;
            try v.parseCLI(alloc, "  foo  ");
            try testing.expectEqualStrings("foo", v.light);
            try testing.expectEqualStrings("foo", v.dark);
        }

        // Light/dark
        {
            var v: Theme = undefined;
            try v.parseCLI(alloc, " light:foo,  dark : bar  ");
            try testing.expectEqualStrings("foo", v.light);
            try testing.expectEqualStrings("bar", v.dark);
        }

        var v: Theme = undefined;
        try testing.expectError(error.ValueRequired, v.parseCLI(alloc, null));
        try testing.expectError(error.ValueRequired, v.parseCLI(alloc, ""));
        try testing.expectError(error.InvalidValue, v.parseCLI(alloc, "light:foo"));
        try testing.expectError(error.InvalidValue, v.parseCLI(alloc, "dark:foo"));
    }
};

pub const Duration = struct {
    /// Duration in nanoseconds
    duration: u64 = 0,

    const units = [_]struct {
        name: []const u8,
        factor: u64,
    }{
        // The order is important as the first factor that matches will be the
        // default unit that is used for formatting.
        .{ .name = "y", .factor = 365 * std.time.ns_per_day },
        .{ .name = "w", .factor = std.time.ns_per_week },
        .{ .name = "d", .factor = std.time.ns_per_day },
        .{ .name = "h", .factor = std.time.ns_per_hour },
        .{ .name = "m", .factor = std.time.ns_per_min },
        .{ .name = "s", .factor = std.time.ns_per_s },
        .{ .name = "ms", .factor = std.time.ns_per_ms },
        .{ .name = "µs", .factor = std.time.ns_per_us },
        .{ .name = "us", .factor = std.time.ns_per_us },
        .{ .name = "ns", .factor = 1 },
    };

    pub fn clone(self: *const Duration, _: Allocator) error{}!Duration {
        return .{ .duration = self.duration };
    }

    pub fn equal(self: Duration, other: Duration) bool {
        return self.duration == other.duration;
    }

    pub fn round(self: Duration, to: u64) Duration {
        return .{ .duration = self.duration / to * to };
    }

    pub fn lte(self: Duration, other: Duration) bool {
        return self.duration <= other.duration;
    }

    pub fn parseCLI(input: ?[]const u8) !Duration {
        var remaining = input orelse return error.ValueRequired;

        var value: ?u64 = null;
        while (remaining.len > 0) {
            // Skip over whitespace before the number
            while (remaining.len > 0 and std.ascii.isWhitespace(remaining[0])) {
                remaining = remaining[1..];
            }

            // There was whitespace at the end, that's OK
            if (remaining.len == 0) break;

            // Find the longest number
            const number: u64 = number: {
                var prev_number: ?u64 = null;
                var prev_remaining: ?[]const u8 = null;
                for (1..remaining.len + 1) |index| {
                    prev_number = std.fmt.parseUnsigned(u64, remaining[0..index], 10) catch {
                        if (prev_remaining) |prev| remaining = prev;
                        break :number prev_number;
                    };
                    prev_remaining = remaining[index..];
                }
                if (prev_remaining) |prev| remaining = prev;
                break :number prev_number;
            } orelse return error.InvalidValue;

            // A number without a unit is invalid unless the number is
            // exactly zero. In that case, the unit is unambiguous since
            // its all the same.
            if (remaining.len == 0) {
                if (number == 0) {
                    value = 0;
                    break;
                }

                return error.InvalidValue;
            }

            // Find the longest matching unit. Needs to be the longest matching
            // to distinguish 'm' from 'ms'.
            const factor = factor: {
                var prev_factor: ?u64 = null;
                var prev_index: ?usize = null;
                for (1..remaining.len + 1) |index| {
                    const next_factor = next: {
                        for (units) |unit| {
                            if (std.mem.eql(u8, unit.name, remaining[0..index])) {
                                break :next unit.factor;
                            }
                        }
                        break :next null;
                    };
                    if (next_factor) |next| {
                        prev_factor = next;
                        prev_index = index;
                    }
                }
                if (prev_index) |index| {
                    remaining = remaining[index..];
                }
                break :factor prev_factor;
            } orelse return error.InvalidValue;

            // Add our time value to the total. Avoid overflow with saturating math.
            const diff = std.math.mul(u64, number, factor) catch std.math.maxInt(u64);
            value = (value orelse 0) +| diff;
        }

        return if (value) |v| .{ .duration = v } else error.ValueRequired;
    }

    pub fn formatEntry(self: Duration, formatter: formatterpkg.EntryFormatter) !void {
        var buf: [64]u8 = undefined;
        var writer: std.Io.Writer = .fixed(&buf);
        try self.format(&writer);
        try formatter.formatEntry([]const u8, writer.buffered());
    }

    pub fn format(
        self: Duration,
        writer: *std.Io.Writer,
    ) !void {
        var value = self.duration;
        var i: usize = 0;
        for (units) |unit| {
            if (value >= unit.factor) {
                if (i > 0) writer.writeAll(" ") catch unreachable;
                const remainder = value % unit.factor;
                const quotient = (value - remainder) / unit.factor;
                writer.print("{d}{s}", .{ quotient, unit.name }) catch unreachable;
                value = remainder;
                i += 1;
            }
        }
    }

    pub fn cval(self: Duration) usize {
        return @intCast(self.asMilliseconds());
    }

    /// Convenience function to convert to milliseconds since many OS and
    /// library timing functions operate on that timescale.
    pub fn asMilliseconds(self: Duration) c_uint {
        const ms: u64 = std.math.divTrunc(
            u64,
            self.duration,
            std.time.ns_per_ms,
        ) catch std.math.maxInt(c_uint);
        return std.math.cast(c_uint, ms) orelse std.math.maxInt(c_uint);
    }
};

pub const WindowPadding = struct {
    const Self = @This();

    top_left: u32 = 0,
    bottom_right: u32 = 0,

    pub fn clone(self: Self, _: Allocator) error{}!Self {
        return self;
    }

    pub fn equal(self: Self, other: Self) bool {
        return std.meta.eql(self, other);
    }

    pub fn parseCLI(input_: ?[]const u8) !WindowPadding {
        const input = input_ orelse return error.ValueRequired;
        const whitespace = " \t";

        if (std.mem.indexOf(u8, input, ",")) |idx| {
            const input_left = std.mem.trim(u8, input[0..idx], whitespace);
            const input_right = std.mem.trim(u8, input[idx + 1 ..], whitespace);
            const left = std.fmt.parseInt(u32, input_left, 10) catch
                return error.InvalidValue;
            const right = std.fmt.parseInt(u32, input_right, 10) catch
                return error.InvalidValue;
            return .{ .top_left = left, .bottom_right = right };
        } else {
            const value = std.fmt.parseInt(
                u32,
                std.mem.trim(u8, input, whitespace),
                10,
            ) catch return error.InvalidValue;
            return .{ .top_left = value, .bottom_right = value };
        }
    }

    pub fn formatEntry(self: Self, formatter: formatterpkg.EntryFormatter) !void {
        var buf: [128]u8 = undefined;
        if (self.top_left == self.bottom_right) {
            try formatter.formatEntry(
                []const u8,
                std.fmt.bufPrint(
                    &buf,
                    "{}",
                    .{self.top_left},
                ) catch return error.OutOfMemory,
            );
        } else {
            try formatter.formatEntry(
                []const u8,
                std.fmt.bufPrint(
                    &buf,
                    "{},{}",
                    .{ self.top_left, self.bottom_right },
                ) catch return error.OutOfMemory,
            );
        }
    }

    test "parse WindowPadding" {
        const testing = std.testing;

        {
            const v = try WindowPadding.parseCLI("100");
            try testing.expectEqual(WindowPadding{
                .top_left = 100,
                .bottom_right = 100,
            }, v);
        }

        {
            const v = try WindowPadding.parseCLI("100,200");
            try testing.expectEqual(WindowPadding{
                .top_left = 100,
                .bottom_right = 200,
            }, v);
        }

        // Trim whitespace
        {
            const v = try WindowPadding.parseCLI(" 100 , 200 ");
            try testing.expectEqual(WindowPadding{
                .top_left = 100,
                .bottom_right = 200,
            }, v);
        }

        try testing.expectError(error.ValueRequired, WindowPadding.parseCLI(null));
        try testing.expectError(error.InvalidValue, WindowPadding.parseCLI(""));
        try testing.expectError(error.InvalidValue, WindowPadding.parseCLI("a"));
    }
};

/// See scrollbar
pub const Scrollbar = enum {
    system,
    never,
};

/// See scroll-to-bottom
pub const ScrollToBottom = packed struct {
    keystroke: bool = true,
    output: bool = false,

    pub const default: ScrollToBottom = .{};
};

/// See notify-on-command-finish
pub const NotifyOnCommandFinish = enum {
    never,
    unfocused,
    always,
};

/// See notify-on-command-finish-action
pub const NotifyOnCommandFinishAction = packed struct {
    bell: bool = true,
    notify: bool = false,
};

test "parse duration" {
    inline for (Duration.units) |unit| {
        var buf: [16]u8 = undefined;
        const t = try std.fmt.bufPrint(&buf, "0{s}", .{unit.name});
        const d = try Duration.parseCLI(t);
        try std.testing.expectEqual(@as(u64, 0), d.duration);
    }

    inline for (Duration.units) |unit| {
        var buf: [16]u8 = undefined;
        const t = try std.fmt.bufPrint(&buf, "1{s}", .{unit.name});
        const d = try Duration.parseCLI(t);
        try std.testing.expectEqual(unit.factor, d.duration);
    }

    {
        const d = try Duration.parseCLI("0");
        try std.testing.expectEqual(@as(u64, 0), d.duration);
    }

    {
        const d = try Duration.parseCLI("100ns");
        try std.testing.expectEqual(@as(u64, 100), d.duration);
    }

    {
        const d = try Duration.parseCLI("1µs");
        try std.testing.expectEqual(@as(u64, 1000), d.duration);
    }

    {
        const d = try Duration.parseCLI("1µs1ns");
        try std.testing.expectEqual(@as(u64, 1001), d.duration);
    }

    {
        const d = try Duration.parseCLI("1µs 1ns");
        try std.testing.expectEqual(@as(u64, 1001), d.duration);
    }

    {
        const d = try Duration.parseCLI(" 1µs1ns");
        try std.testing.expectEqual(@as(u64, 1001), d.duration);
    }

    {
        const d = try Duration.parseCLI("1µs1ns ");
        try std.testing.expectEqual(@as(u64, 1001), d.duration);
    }

    {
        const d = try Duration.parseCLI("30s");
        try std.testing.expectEqual(@as(u64, 30 * std.time.ns_per_s), d.duration);
    }

    {
        const d = try Duration.parseCLI("584y 49w 23h 34m 33s 709ms 551µs 615ns");
        try std.testing.expectEqual(std.math.maxInt(u64), d.duration);
    }

    // Overflow
    {
        const d = try Duration.parseCLI("600y");
        try std.testing.expectEqual(std.math.maxInt(u64), d.duration);
    }

    // Repeated units
    {
        const d = try Duration.parseCLI("100ns100ns");
        try std.testing.expectEqual(@as(u64, 200), d.duration);
    }

    try std.testing.expectError(error.ValueRequired, Duration.parseCLI(null));
    try std.testing.expectError(error.ValueRequired, Duration.parseCLI(""));
    try std.testing.expectError(error.InvalidValue, Duration.parseCLI("1"));
    try std.testing.expectError(error.InvalidValue, Duration.parseCLI("s"));
    try std.testing.expectError(error.InvalidValue, Duration.parseCLI("1x"));
    try std.testing.expectError(error.InvalidValue, Duration.parseCLI("1 "));
}

test "test format" {
    inline for (Duration.units) |unit| {
        const d: Duration = .{ .duration = unit.factor };
        var actual_buf: [16]u8 = undefined;
        const actual = try std.fmt.bufPrint(&actual_buf, "{f}", .{d});
        var expected_buf: [16]u8 = undefined;
        const expected = if (!std.mem.eql(u8, unit.name, "us"))
            try std.fmt.bufPrint(&expected_buf, "1{s}", .{unit.name})
        else
            "1µs";
        try std.testing.expectEqualSlices(u8, expected, actual);
    }
}

test "test entryFormatter" {
    var buf: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer buf.deinit();

    var p: Duration = .{ .duration = std.math.maxInt(u64) };
    try p.formatEntry(formatterpkg.entryFormatter("a", &buf.writer));
    try std.testing.expectEqualStrings("a = 584y 49w 23h 34m 33s 709ms 551µs 615ns\n", buf.written());
}

const TestIterator = struct {
    data: []const []const u8,
    i: usize = 0,

    pub fn next(self: *TestIterator) ?[]const u8 {
        if (self.i >= self.data.len) return null;
        const result = self.data[self.i];
        self.i += 1;
        return result;
    }
};

test "parse hook: invalid command" {
    const testing = std.testing;
    var cfg = try Config.default(testing.allocator);
    defer cfg.deinit();
    const alloc = cfg._arena.?.allocator();

    var it: TestIterator = .{ .data = &.{"foo"} };
    try testing.expect(try cfg.parseManuallyHook(alloc, "--command", &it));
    try testing.expect(cfg.command == null);
}

test "parse e: command only" {
    const testing = std.testing;
    var cfg = try Config.default(testing.allocator);
    defer cfg.deinit();
    const alloc = cfg._arena.?.allocator();

    var it: TestIterator = .{ .data = &.{"foo"} };
    try testing.expect(!try cfg.parseManuallyHook(alloc, "-e", &it));

    const cmd = cfg.@"initial-command".?;
    try testing.expect(cmd == .direct);
    try testing.expectEqual(cmd.direct.len, 1);
    try testing.expectEqualStrings(cmd.direct[0], "foo");
}

test "parse e: command and args" {
    const testing = std.testing;
    var cfg = try Config.default(testing.allocator);
    defer cfg.deinit();
    const alloc = cfg._arena.?.allocator();

    var it: TestIterator = .{ .data = &.{ "echo", "foo", "bar baz" } };
    try testing.expect(!try cfg.parseManuallyHook(alloc, "-e", &it));

    const cmd = cfg.@"initial-command".?;
    try testing.expect(cmd == .direct);
    try testing.expectEqual(cmd.direct.len, 3);
    try testing.expectEqualStrings(cmd.direct[0], "echo");
    try testing.expectEqualStrings(cmd.direct[1], "foo");
    try testing.expectEqualStrings(cmd.direct[2], "bar baz");
}

test "clone default" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var source = try Config.default(alloc);
    defer source.deinit();
    var dest = try source.clone(alloc);
    defer dest.deinit();

    // Should have no changes
    var it = source.changeIterator(&dest);
    try testing.expectEqual(@as(?Key, null), it.next());

    // I want to do this but this doesn't work (the API doesn't work)
    // try testing.expectEqualDeep(dest, source);
}

test "clone preserves conditional state" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var a = try Config.default(alloc);
    defer a.deinit();
    a._conditional_state.theme = .dark;
    try testing.expectEqual(.dark, a._conditional_state.theme);
    var dest = try a.clone(alloc);
    defer dest.deinit();

    // Should have no changes
    var it = a.changeIterator(&dest);
    try testing.expectEqual(@as(?Key, null), it.next());

    // Should have the same conditional state
    try testing.expectEqual(.dark, dest._conditional_state.theme);
}

test "clone can then change conditional state" {
    // This tests a particular bug sequence where:
    //   1. Load light
    //   2. Convert to dark
    //   3. Clone dark
    //   4. Convert to light
    //   5. Config is still dark (bug)
    const testing = std.testing;
    const alloc = testing.allocator;
    var arena = ArenaAllocator.init(alloc);
    defer arena.deinit();
    const alloc_arena = arena.allocator();

    // Setup our test theme
    var td = try internal_os.TempDir.init();
    defer td.deinit();
    var buf: [4096]u8 = undefined;
    {
        var file = try td.dir.createFile(testing.io, "theme_light", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_light"));
        try writer.end();
    }
    {
        var file = try td.dir.createFile(testing.io, "theme_dark", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_dark"));
        try writer.end();
    }
    var light_buf: [std.fs.max_path_bytes]u8 = undefined;
    const light = light_buf[0..try td.dir.realPathFile(testing.io, "theme_light", &light_buf)];
    var dark_buf: [std.fs.max_path_bytes]u8 = undefined;
    const dark = dark_buf[0..try td.dir.realPathFile(testing.io, "theme_dark", &dark_buf)];

    var cfg_light = try Config.default(alloc);
    defer cfg_light.deinit();
    var it: TestIterator = .{ .data = &.{
        try std.fmt.allocPrint(
            alloc_arena,
            "--theme=light:{s},dark:{s}",
            .{ light, dark },
        ),
    } };
    try cfg_light.loadIter(alloc, &it);
    try cfg_light.finalize();

    var cfg_dark = (try cfg_light.changeConditionalState(.{ .theme = .dark })).?;
    defer cfg_dark.deinit();

    try testing.expectEqual(Color{
        .r = 0xEE,
        .g = 0xEE,
        .b = 0xEE,
    }, cfg_dark.background);

    var cfg_clone = try cfg_dark.clone(alloc);
    defer cfg_clone.deinit();
    try testing.expectEqual(Color{
        .r = 0xEE,
        .g = 0xEE,
        .b = 0xEE,
    }, cfg_clone.background);

    var cfg_light2 = (try cfg_clone.changeConditionalState(.{ .theme = .light })).?;
    defer cfg_light2.deinit();
    try testing.expectEqual(Color{
        .r = 0xFF,
        .g = 0xFF,
        .b = 0xFF,
    }, cfg_light2.background);
}

test "clone preserves conditional set" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    var it: TestIterator = .{ .data = &.{
        "--theme=light:foo,dark:bar",
        "--window-theme=auto",
    } };
    try cfg.loadIter(alloc, &it);
    try cfg.finalize();

    var clone1 = try cfg.clone(alloc);
    defer clone1.deinit();

    try testing.expect(clone1._conditional_set.contains(.theme));
}

test "working-directory expands tilde" {
    const testing = std.testing;
    const io = testing.io;
    const alloc = testing.allocator;
    var environ_map = try testing.environ.createMap(testing.allocator);
    defer environ_map.deinit();

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    var it: TestIterator = .{ .data = &.{
        "--working-directory=~/projects/ghostty",
    } };
    try cfg.loadIter(alloc, &it);
    try cfg.finalize();

    var buf: [std.fs.max_path_bytes]u8 = undefined;
    const expected = internal_os.expandHome(
        io,
        &environ_map,
        "~/projects/ghostty",
        &buf,
    ) catch "~/projects/ghostty";
    try testing.expectEqualStrings(expected, cfg.@"working-directory".?.value().?);
}

test "changed" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var source = try Config.default(alloc);
    defer source.deinit();
    var dest = try source.clone(alloc);
    defer dest.deinit();
    dest.@"font-thicken" = true;

    try testing.expect(source.changed(&dest, .@"font-thicken"));
    try testing.expect(!source.changed(&dest, .@"font-size"));
}

test "changeConditionalState ignores irrelevant changes" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--theme=foo",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expect(try cfg.changeConditionalState(
            .{ .theme = .dark },
        ) == null);
    }
}

test "changeConditionalState applies relevant changes" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--theme=light:foo,dark:bar",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        var cfg2 = (try cfg.changeConditionalState(.{ .theme = .dark })).?;
        defer cfg2.deinit();

        try testing.expect(cfg2._conditional_set.contains(.theme));
    }
}
test "theme loading" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var arena = ArenaAllocator.init(alloc);
    defer arena.deinit();
    const alloc_arena = arena.allocator();

    // Setup our test theme
    var td = try internal_os.TempDir.init();
    defer td.deinit();
    var buf: [4096]u8 = undefined;
    {
        var file = try td.dir.createFile(testing.io, "theme", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_simple"));
        try writer.end();
    }
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path = path_buf[0..try td.dir.realPathFile(testing.io, "theme", &path_buf)];

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    var it: TestIterator = .{ .data = &.{
        try std.fmt.allocPrint(alloc_arena, "--theme={s}", .{path}),
    } };
    try cfg.loadIter(alloc, &it);
    try cfg.finalize();

    try testing.expectEqual(Color{
        .r = 0x12,
        .g = 0x3A,
        .b = 0xBC,
    }, cfg.background);

    // Not a conditional theme
    try testing.expect(!cfg._conditional_set.contains(.theme));
}

test "theme loading preserves conditional state" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var arena = ArenaAllocator.init(alloc);
    defer arena.deinit();
    const alloc_arena = arena.allocator();

    // Setup our test theme
    var td = try internal_os.TempDir.init();
    defer td.deinit();
    var buf: [4096]u8 = undefined;
    {
        var file = try td.dir.createFile(testing.io, "theme", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_simple"));
        try writer.end();
    }
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path = path_buf[0..try td.dir.realPathFile(testing.io, "theme", &path_buf)];

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    cfg._conditional_state = .{ .theme = .dark };
    var it: TestIterator = .{ .data = &.{
        try std.fmt.allocPrint(alloc_arena, "--theme={s}", .{path}),
    } };
    try cfg.loadIter(alloc, &it);
    try cfg.finalize();

    try testing.expect(cfg._conditional_state.theme == .dark);
}

test "theme priority is lower than config" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var arena = ArenaAllocator.init(alloc);
    defer arena.deinit();
    const alloc_arena = arena.allocator();

    // Setup our test theme
    var td = try internal_os.TempDir.init();
    defer td.deinit();
    var buf: [4096]u8 = undefined;
    {
        var file = try td.dir.createFile(testing.io, "theme", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_simple"));
        try writer.end();
    }
    var path_buf: [std.fs.max_path_bytes]u8 = undefined;
    const path = path_buf[0..try td.dir.realPathFile(testing.io, "theme", &path_buf)];

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    var it: TestIterator = .{ .data = &.{
        "--background=#ABCDEF",
        try std.fmt.allocPrint(alloc_arena, "--theme={s}", .{path}),
    } };
    try cfg.loadIter(alloc, &it);
    try cfg.finalize();

    try testing.expectEqual(Color{
        .r = 0xAB,
        .g = 0xCD,
        .b = 0xEF,
    }, cfg.background);
}

test "theme loading correct light/dark" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var arena = ArenaAllocator.init(alloc);
    defer arena.deinit();
    const alloc_arena = arena.allocator();

    // Setup our test theme
    var td = try internal_os.TempDir.init();
    defer td.deinit();
    var buf: [4096]u8 = undefined;
    {
        var file = try td.dir.createFile(testing.io, "theme_light", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_light"));
        try writer.end();
    }
    {
        var file = try td.dir.createFile(testing.io, "theme_dark", .{});
        defer file.close(testing.io);
        var writer = file.writer(testing.io, &buf);
        try writer.interface.writeAll(@embedFile("testdata/theme_dark"));
        try writer.end();
    }
    var light_buf: [std.fs.max_path_bytes]u8 = undefined;
    const light = light_buf[0..try td.dir.realPathFile(testing.io, "theme_light", &light_buf)];
    var dark_buf: [std.fs.max_path_bytes]u8 = undefined;
    const dark = dark_buf[0..try td.dir.realPathFile(testing.io, "theme_dark", &dark_buf)];

    // Light
    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            try std.fmt.allocPrint(
                alloc_arena,
                "--theme=light:{s},dark:{s}",
                .{ light, dark },
            ),
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expectEqual(Color{
            .r = 0xFF,
            .g = 0xFF,
            .b = 0xFF,
        }, cfg.background);
    }

    // Dark
    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        cfg._conditional_state = .{ .theme = .dark };
        var it: TestIterator = .{ .data = &.{
            try std.fmt.allocPrint(
                alloc_arena,
                "--theme=light:{s},dark:{s}",
                .{ light, dark },
            ),
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expectEqual(Color{
            .r = 0xEE,
            .g = 0xEE,
            .b = 0xEE,
        }, cfg.background);
    }

    // Light to Dark
    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            try std.fmt.allocPrint(
                alloc_arena,
                "--theme=light:{s},dark:{s}",
                .{ light, dark },
            ),
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        var new = (try cfg.changeConditionalState(.{ .theme = .dark })).?;
        defer new.deinit();
        try testing.expectEqual(Color{
            .r = 0xEE,
            .g = 0xEE,
            .b = 0xEE,
        }, new.background);
    }
}

test "theme specifying light/dark changes window-theme from auto" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--theme=light:foo,dark:bar",
            "--window-theme=auto",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expect(cfg.@"window-theme" == .system);
    }
}

test "theme specifying light/dark sets theme usage in conditional state" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--theme=light:foo,dark:bar",
            "--window-theme=auto",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expect(cfg.@"window-theme" == .system);
        try testing.expect(cfg._conditional_set.contains(.theme));
    }
}

test "scrollback limits" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    try testing.expectEqual(
        @as(usize, 50_000_000),
        cfg.@"scrollback-limit-bytes".value,
    );
    try testing.expectEqual(
        std.math.maxInt(usize),
        cfg.@"scrollback-limit-lines".value,
    );

    var it: TestIterator = .{ .data = &.{
        "--scrollback-limit-bytes=1234",
        "--scrollback-limit-lines=567",
    } };
    try cfg.loadIter(alloc, &it);

    try testing.expectEqual(
        @as(usize, 1234),
        cfg.@"scrollback-limit-bytes".value,
    );
    try testing.expectEqual(
        @as(usize, 567),
        cfg.@"scrollback-limit-lines".value,
    );

    var unlimited_it: TestIterator = .{ .data = &.{
        "--scrollback-limit-bytes=unlimited",
        "--scrollback-limit-lines=unlimited",
    } };
    try cfg.loadIter(alloc, &unlimited_it);

    try testing.expectEqual(
        std.math.maxInt(usize),
        cfg.@"scrollback-limit-bytes".value,
    );
    try testing.expectEqual(
        std.math.maxInt(usize),
        cfg.@"scrollback-limit-lines".value,
    );

    var reset_it: TestIterator = .{ .data = &.{
        "--scrollback-limit-bytes=",
        "--scrollback-limit-lines=",
    } };
    try cfg.loadIter(alloc, &reset_it);

    try testing.expectEqual(
        @as(usize, 50_000_000),
        cfg.@"scrollback-limit-bytes".value,
    );
    try testing.expectEqual(
        std.math.maxInt(usize),
        cfg.@"scrollback-limit-lines".value,
    );
}

test "compatibility: scrollback-limit renamed to bytes" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var cfg = try Config.default(alloc);
    defer cfg.deinit();
    var it: TestIterator = .{ .data = &.{
        "--scrollback-limit=1234",
    } };
    try cfg.loadIter(alloc, &it);

    try testing.expectEqual(
        @as(usize, 1234),
        cfg.@"scrollback-limit-bytes".value,
    );

    var unlimited_it: TestIterator = .{ .data = &.{
        "--scrollback-limit=unlimited",
    } };
    try cfg.loadIter(alloc, &unlimited_it);

    try testing.expectEqual(
        std.math.maxInt(usize),
        cfg.@"scrollback-limit-bytes".value,
    );
}

test "compatibility: gtk-single-instance desktop" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--gtk-single-instance=desktop",
        } };
        try cfg.loadIter(alloc, &it);

        // We need to test this BEFORE finalize, because finalize will
        // convert our detect to a real value.
        try testing.expectEqual(
            GtkSingleInstance.detect,
            cfg.@"gtk-single-instance",
        );
    }
}

test "compatibility: removed cursor-invert-fg-bg" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--cursor-invert-fg-bg",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expectEqual(
            TerminalColor.@"cell-foreground",
            cfg.@"cursor-color",
        );
        try testing.expectEqual(
            TerminalColor.@"cell-background",
            cfg.@"cursor-text",
        );
    }
}

test "compatibility: removed selection-invert-fg-bg" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--selection-invert-fg-bg",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expectEqual(
            TerminalColor.@"cell-background",
            cfg.@"selection-foreground",
        );
        try testing.expectEqual(
            TerminalColor.@"cell-foreground",
            cfg.@"selection-background",
        );
    }
}

test "compatibility: removed bold-is-bright" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--bold-is-bright",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();

        try testing.expectEqual(
            BoldColor.bright,
            cfg.@"bold-color",
        );
    }
}

test "compatibility: window new-window" {
    const testing = std.testing;
    const alloc = testing.allocator;

    {
        var cfg = try Config.default(alloc);
        defer cfg.deinit();
        var it: TestIterator = .{ .data = &.{
            "--macos-dock-drop-behavior=window",
        } };
        try cfg.loadIter(alloc, &it);
        try cfg.finalize();
        try testing.expectEqual(
            MacOSDockDropBehavior.@"new-window",
            cfg.@"macos-dock-drop-behavior",
        );
    }
}
