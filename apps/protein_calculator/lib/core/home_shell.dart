import 'dart:math' as math;

import 'package:design/widgets/sliding_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/core/router.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/knit.dart';
import 'package:protein_calculator/core/widgets/recipe_icon.dart';
import 'package:protein_calculator/core/widgets/shaker_icon.dart';
import 'package:protein_calculator/core/widgets/snow.dart';
import 'package:protein_calculator/features/today/month_recap_banner.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// Tab bar scaffold shared by the five main tabs.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// Tapping the active tab again brings it back to its root page, closing
  /// any sheet or dialog open over it.
  void _select(int index) {
    if (index == navigationShell.currentIndex) {
      navigationShell.route.branches[index].navigatorKey.currentState?.popUntil(
        (route) => route is! PopupRoute,
      );
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shared = SharedLocalizations.of(context);
    final christmas = ref.watch(christmasActiveProvider);
    final tabs = [
      (const ShakerIcon(), l10n.tabToday),
      (const Icon(LucideIcons.refrigerator), l10n.tabProducts),
      (const Icon(LucideIcons.history), l10n.tabHistory),
      (const Icon(LucideIcons.chartColumn), l10n.tabStats),
      (const Icon(LucideIcons.menu), l10n.tabMenu),
    ];
    final bar = _TabBar(
      tabs: tabs,
      selectedIndex: navigationShell.currentIndex,
      onSelected: _select,
      addLabel: l10n.addEntry,
      closeLabel: shared.close,
      // From the left, or the top: the recipe ends next to the add button.
      choices: [
        (
          l10n.addMenuEntry,
          LucideIcons.utensils,
          KnitMotifs.utensils,
          AppRoutes.newEntry,
        ),
        (
          l10n.recipeButton,
          recipeIcon,
          KnitMotifs.cookingPot,
          AppRoutes.newRecipeForDay,
        ),
      ],
      onChoice: (route) => context.push(route),
      // In landscape, height is scarce: the bar stands on the left.
      vertical: MediaQuery.orientationOf(context) == Orientation.landscape,
      knitted: christmas,
    );
    // From December 1 to 25, snow falls over the pages, behind the tab bar,
    // and settles at their foot.
    // Always in the same stack, so turning the theme on or off from the menu
    // keeps the pages and their state.
    final pages = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: navigationShell),
        if (christmas) ...[
          const Positioned.fill(child: Snowfall()),
          const Positioned(left: 0, right: 0, bottom: 0, child: SnowBank()),
        ],
        // At the start of a month, the recap of the one just ended, over
        // the foot of every tab.
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Center(child: MonthRecapBanner()),
            ),
          ),
        ),
      ],
    );
    return bar.vertical
        ? Scaffold(
            body: Row(
              children: [
                bar,
                // The bar already keeps clear of the left edge cutouts.
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    child: pages,
                  ),
                ),
              ],
            ),
          )
        : Scaffold(body: pages, bottomNavigationBar: bar);
  }
}

/// Floating pill of tab icons, next to a round button adding an entry from
/// any tab: at the bottom, or on the left when [vertical]. The button turns
/// the pill over, its back showing what can be added, see [_AddMenuRoute].
class _TabBar extends StatefulWidget {
  const _TabBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    required this.addLabel,
    required this.closeLabel,
    required this.choices,
    required this.onChoice,
    required this.vertical,
    this.knitted = false,
  });

  /// Knitted motif of each tab, in the order of [tabs].
  static const _motifs = [
    KnitMotifs.today,
    KnitMotifs.products,
    KnitMotifs.history,
    KnitMotifs.stats,
    KnitMotifs.menu,
  ];

  final List<(Widget, String)> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final String addLabel;
  final String closeLabel;

  /// Name, icon, knitted icon and route of each choice of the add button,
  /// from the left or the top.
  final List<(String, IconData, List<String>, String)> choices;

  /// Opens the route of the choice tapped.
  final ValueChanged<String> onChoice;
  final bool vertical;

  /// Whether the pill and the add button are knitted, for Christmas.
  final bool knitted;

  /// Thickness of the pill and size of the add button.
  static const _thickness = 60.0;

  /// Length of a tab in the vertical pill, shortened down to
  /// [_minTabLength] on a screen too low for all the tabs.
  static const _tabLength = 46.0;
  static const _minTabLength = 40.0;
  static const _gap = 4.0;

  @override
  State<_TabBar> createState() => _TabBarState();
}

class _TabBarState extends State<_TabBar> {
  /// The pill, whose place the menu turns over.
  final _pillKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    if (!widget.vertical) return _build(context, _TabBar._tabLength);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Room left for the tabs once the system bars, the padding, the add
        // button, the space before it and the padding of the pill are set
        // aside.
        final room =
            constraints.maxHeight -
            MediaQuery.paddingOf(context).vertical -
            24 -
            _TabBar._thickness -
            12 -
            12 +
            _TabBar._gap;
        return _build(
          context,
          (room / widget.tabs.length - _TabBar._gap).clamp(
            _TabBar._minTabLength,
            _TabBar._tabLength,
          ),
        );
      },
    );
  }

  /// Turns the pill over to show the choices, and opens the one tapped.
  Future<void> _openMenu(Widget pill, BuildContext buttonContext) async {
    final navigator = Navigator.of(context);
    // Where in the navigator, which keeps clear of the camera cutout in
    // landscape: see the builder of the app.
    final origin = navigator.context.findRenderObject();
    Rect rectOf(BuildContext context) {
      final box = context.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero, ancestor: origin) & box.size;
    }

    final route = await navigator.push(
      _AddMenuRoute(
        pillRect: rectOf(_pillKey.currentContext!),
        buttonRect: rectOf(buttonContext),
        pill: pill,
        vertical: widget.vertical,
        knitted: widget.knitted,
        closeLabel: widget.closeLabel,
        choices: widget.choices,
      ),
    );
    if (route != null && mounted) widget.onChoice(route);
  }

  Widget _build(BuildContext context, double tabLength) {
    final colors = AppColors.of(context);
    final vertical = widget.vertical;
    final direction = vertical ? Axis.vertical : Axis.horizontal;

    final pillWidth = vertical ? _TabBar._thickness : null;
    final pillHeight = vertical
        ? widget.tabs.length * (tabLength + _TabBar._gap) - _TabBar._gap + 12
        : _TabBar._thickness;
    final pill = widget.knitted
        ? _knittedPill(context, pillWidth, pillHeight, direction)
        : Container(
            width: pillWidth,
            height: pillHeight,
            padding: const EdgeInsets.all(6),
            decoration: ShapeDecoration(
              color: colors.surface,
              shape: StadiumBorder(side: BorderSide(color: colors.divider)),
            ),
            child: SlidingSelector(
              selectedIndex: widget.selectedIndex,
              gap: _TabBar._gap,
              direction: direction,
              shape: const StadiumBorder(),
              children: [
                for (final (index, (icon, label)) in widget.tabs.indexed)
                  _Tab(
                    icon: icon,
                    label: label,
                    selected: index == widget.selectedIndex,
                    onTap: () => widget.onSelected(index),
                  ),
              ],
            ),
          );
    final addButton = Builder(
      builder: (context) {
        void add() => _openMenu(pill, context);
        return widget.knitted
            ? _knittedAddButton(colors, add)
            : SizedBox.square(
                dimension: _TabBar._thickness,
                child: IconButton.filled(
                  onPressed: add,
                  tooltip: widget.addLabel,
                  style: IconButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                  ),
                  icon: const Icon(LucideIcons.plus, size: 28),
                ),
              );
      },
    );
    final keyedPill = KeyedSubtree(key: _pillKey, child: pill);

    return ColoredBox(
      // At the bottom, the knitted bar lies in the snow of the bank above it.
      color: widget.knitted && !vertical ? snowWhite : colors.background,
      child: SafeArea(
        top: vertical,
        right: !vertical,
        child: Padding(
          padding: vertical
              ? const EdgeInsets.fromLTRB(12, 12, 4, 12)
              : const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Flex(
            direction: direction,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (vertical) keyedPill else Expanded(child: keyedPill),
              SizedBox(
                width: vertical ? null : 12,
                height: vertical ? 12 : null,
              ),
              addButton,
            ],
          ),
        ),
      ),
    );
  }

  /// The pill knitted for Christmas, see [KnitTabBackground]: the tabs stay
  /// for the touches, the tooltips and screen readers, their icons knitted
  /// in the wool instead of drawn over it.
  Widget _knittedPill(
    BuildContext context,
    double? width,
    double? height,
    Axis direction,
  ) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    final vertical = widget.vertical;
    return Container(
      width: width,
      height: height,
      decoration: const ShapeDecoration(shape: StadiumBorder()),
      clipBehavior: Clip.antiAlias,
      // Knitted again at each frame of the slide of the selection: apart
      // from the rest of the screen.
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.selectedIndex.toDouble()),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, selection, child) => CustomPaint(
            painter: KnitTabBackground(
              colors: AppColors.of(context),
              proteinColors: ProteinColors.of(context),
              motifs: _TabBar._motifs,
              selection: selection,
              vertical: vertical,
              padding: 6,
              gap: _TabBar._gap,
            ),
            child: child,
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Flex(
              direction: direction,
              children: [
                for (final (index, (icon, label)) in widget.tabs.indexed) ...[
                  if (index > 0)
                    SizedBox(
                      width: vertical ? null : _TabBar._gap,
                      height: vertical ? _TabBar._gap : null,
                    ),
                  Expanded(
                    child: _Tab(
                      icon: icon,
                      label: label,
                      selected: index == widget.selectedIndex,
                      knitted: true,
                      onTap: () => widget.onSelected(index),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The add button knitted in red, with a white plus.
  Widget _knittedAddButton(AppColors colors, VoidCallback onTap) => Tooltip(
    message: widget.addLabel,
    child: Semantics(
      button: true,
      child: Material(
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            size: const Size.square(_TabBar._thickness),
            painter: KnitButtonPainter(colors),
          ),
        ),
      ),
    ),
  );
}

/// Icon of a tab; its name shows as a tooltip and is read by screen readers.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.knitted = false,
  });

  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Whether the icon is knitted in the pill rather than drawn: the tab
  /// then only takes the touches.
  final bool knitted;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Center(
              child: IconTheme(
                data: IconThemeData(
                  size: 22,
                  color: knitted
                      ? Colors.transparent
                      : selected
                      ? AppColors.of(context).onSelection
                      : AppColors.of(context).textSecondary,
                ),
                child: icon,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choices of the add button: the pill of the tabs turns over in its place,
/// its back showing them side by side, over the screen dimmed, while the
/// button turns into a cross closing them. Pops with the route of the choice
/// tapped.
class _AddMenuRoute extends PopupRoute<String> {
  _AddMenuRoute({
    required this.pillRect,
    required this.buttonRect,
    required this.pill,
    required this.vertical,
    required this.closeLabel,
    required this.choices,
    this.knitted = false,
  });

  /// Where the pill and the add button are on the screen.
  final Rect pillRect;
  final Rect buttonRect;

  /// The pill of the tabs, shown while it turns over.
  final Widget pill;

  /// Whether the tab bar stands on the left: the pill then turns about its
  /// height, its choices one above the other.
  final bool vertical;
  final String closeLabel;

  /// Whether the button is knitted, as in the tab bar.
  final bool knitted;

  /// Name, icon, knitted icon and route of each choice, from the left or
  /// the top.
  final List<(String, IconData, List<String>, String)> choices;

  /// The places of the back of the pill and of the icons of the choices,
  /// where they are knitted, see [KnitMenuBackground].
  final _backKey = GlobalKey();
  late final _iconKeys = [for (final _ in choices) GlobalKey()];

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.4);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => closeLabel;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final colors = AppColors.of(context);
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      children: [
        Positioned.fromRect(
          rect: pillRect,
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, _) {
              final turn = still
                  ? (animation.value > 0 ? 1.0 : 0.0)
                  : curved.value;
              final angle = turn * math.pi;
              final showsBack = angle > math.pi / 2;
              // A little perspective, so the pill seems to turn in depth.
              final matrix = Matrix4.identity()..setEntry(3, 2, 0.0015);
              if (vertical) {
                matrix.rotateY(angle);
              } else {
                matrix.rotateX(angle);
              }
              return Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: showsBack
                    // The back, turned again to read the right way.
                    ? Transform(
                        alignment: Alignment.center,
                        transform: vertical
                            ? Matrix4.rotationY(math.pi)
                            : Matrix4.rotationX(math.pi),
                        child: _back(context),
                      )
                    : IgnorePointer(child: ExcludeSemantics(child: pill)),
              );
            },
          ),
        ),
        Positioned.fromRect(
          rect: buttonRect,
          child: knitted
              ? _knittedClose(context, animation)
              : IconButton.filled(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: closeLabel,
                  style: IconButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                  ),
                  icon: RotationTransition(
                    turns: Tween(begin: 0.0, end: 1 / 8).animate(animation),
                    child: const Icon(LucideIcons.plus, size: 28),
                  ),
                ),
        ),
      ],
    );
  }

  /// The back of the pill: the choices, on the color of the structure of
  /// the app, as the outline of the shaker, or knitted as the pill.
  Widget _back(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final background = colors.structure;
    final ink =
        knitted ||
            ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : colors.background;
    final line = ink.withValues(alpha: 0.3);

    Widget choice(int index) {
      final (label, iconData, _, route) = choices[index];
      // Knitted in the wool, in its place, a little larger.
      final icon = knitted
          ? SizedBox.square(dimension: 34, key: _iconKeys[index])
          : Icon(iconData, size: vertical ? 22 : 20, color: ink);
      final content = vertical
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: textTheme.labelSmall!.copyWith(color: ink),
                  ),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(width: 8),
                // Smaller rather than cut when the half of the pill is
                // narrow, as "Préparation" on a small phone.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: textTheme.bodyLarge!.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            );
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: () => Navigator.of(context).pop(route),
          child: Padding(
            // Clear of the rounded ends of the pill.
            padding: vertical
                ? const EdgeInsets.all(6)
                : const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: content,
          ),
        ),
      );
    }

    final row = Flex(
      direction: vertical ? Axis.vertical : Axis.horizontal,
      children: [
        for (var index = 0; index < choices.length; index++) ...[
          // Knitted in the wool between two choices.
          if (index > 0 && !knitted)
            vertical
                ? Divider(
                    height: 1.5,
                    thickness: 1.5,
                    indent: 12,
                    endIndent: 12,
                    color: line,
                  )
                : VerticalDivider(
                    width: 1.5,
                    thickness: 1.5,
                    indent: 14,
                    endIndent: 14,
                    color: line,
                  ),
          Expanded(child: choice(index)),
        ],
      ],
    );
    return Material(
      color: knitted ? Colors.transparent : background,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: knitted
          // Knitted once: the bar turns it over as it is.
          ? RepaintBoundary(
              child: CustomPaint(
                key: _backKey,
                painter: KnitMenuBackground(
                  colors: ProteinColors.of(context),
                  vertical: vertical,
                  box: _backKey,
                  icons: [
                    for (final (index, (_, _, motif, _)) in choices.indexed)
                      (_iconKeys[index], motif),
                  ],
                ),
                child: row,
              ),
            )
          : row,
    );
  }

  /// The knitted add button, whose plus turns into a knitted cross: the
  /// stitches cannot turn as a drawn icon does.
  Widget _knittedClose(BuildContext context, Animation<double> animation) {
    final colors = AppColors.of(context);
    Widget button(List<String> motif) => CustomPaint(
      size: buttonRect.size,
      painter: KnitButtonPainter(colors, motif: motif),
    );
    return Tooltip(
      message: closeLabel,
      child: Semantics(
        button: true,
        child: Material(
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(),
            child: Stack(
              children: [
                button(KnitMotifs.plus),
                FadeTransition(
                  opacity: animation,
                  child: button(KnitMotifs.cross),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
