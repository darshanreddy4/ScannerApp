import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../qr/presentation/active_shares_banner.dart';
import '../../../scanner/presentation/add_content.dart';
import '../../../settings/presentation/settings_view.dart';
import '../../../tools/presentation/tools_view.dart';
import '../../domain/entities/scanned_document.dart';
import '../bloc/documents_cubit.dart';
import '../widgets/folder_editor.dart';
import '../widgets/folder_style.dart';
import '../widgets/home_top_bar.dart';
import '../widgets/document_actions.dart' show confirmOwner;
import '../widgets/document_widgets.dart';
import '../widgets/expiring_banner.dart';
import '../widgets/refresh_on_return.dart';
import '../../../../core/widgets/text.dart';
import '../../../../core/i18n/tr.dart';

/// Floating action pill: tap the camera to scan immediately, or "+" for more options.
class ScanFab extends StatelessWidget {
  const ScanFab({super.key, this.folderId});
  final String? folderId;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.primary,
    elevation: 3,
    shadowColor: Colors.black38,
    borderRadius: BorderRadius.circular(28),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => startScan(context, folderId: folderId),
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(28)),
          child: const Padding(
            padding: EdgeInsetsDirectional.fromSTEB(22, 16, 16, 16),
            child: Icon(AppIcons.camera, color: Colors.white),
          ),
        ),
        Container(width: 1, height: 26, color: Colors.white38),
        InkWell(
          onTap: () => showAddSheet(context, folderId: folderId),
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
          child: const Padding(
            padding: EdgeInsetsDirectional.fromSTEB(16, 16, 22, 16),
            child: Icon(AppIcons.add, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final selecting = context.select((DocumentsCubit c) => c.state.selecting);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    final pages = IndexedStack(index: _tab, children: const [_DocumentsView(), ToolsView(), SettingsView()]);
    return RefreshOnReturn(
      child: PopScope(
        canPop: !selecting,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.read<DocumentsCubit>().clearSelection();
        },
        child: Scaffold(
          appBar: _tab == 0 ? const DocumentsAppBar(title: 'Documents', home: true) : HomeTopBar(title: _tab == 1 ? 'Tools' : 'Settings'),
          body: wide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _tab,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (i) => setState(() => _tab = i),
                      destinations: const [
                        NavigationRailDestination(icon: Icon(AppIcons.home), selectedIcon: Icon(AppIcons.homeActive), label: Text('Documents')),
                        NavigationRailDestination(icon: Icon(AppIcons.tools), selectedIcon: Icon(AppIcons.toolsActive), label: Text('Tools')),
                        NavigationRailDestination(icon: Icon(AppIcons.settings), selectedIcon: Icon(AppIcons.settingsActive), label: Text('Settings')),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: pages),
                  ],
                )
              : pages,
          floatingActionButton: _tab == 0 && !selecting ? const ScanFab() : null,
          bottomNavigationBar: wide
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Divider(),
                    NavigationBar(
                      selectedIndex: _tab,
                      height: 64,
                      onDestinationSelected: (i) => setState(() => _tab = i),
                      destinations: const [
                        NavigationDestination(icon: Icon(AppIcons.home), selectedIcon: Icon(AppIcons.homeActive), label: 'Documents'),
                        NavigationDestination(icon: Icon(AppIcons.tools), selectedIcon: Icon(AppIcons.toolsActive), label: 'Tools'),
                        NavigationDestination(icon: Icon(AppIcons.settings), selectedIcon: Icon(AppIcons.settingsActive), label: 'Settings'),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _DocumentsView extends StatefulWidget {
  const _DocumentsView();

  @override
  State<_DocumentsView> createState() => _DocumentsViewState();
}

class _DocumentsViewState extends State<_DocumentsView> {
  final _search = TextEditingController();
  Timer? _textDebounce;
  String _query = '';
  bool _favoritesOnly = false;
  String? _tag;

  @override
  void dispose() {
    _textDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _newFolder() async {
    final edit = await showFolderEditor(context, title: 'New folder');
    if (edit == null || !mounted) return;
    final failure = await context.read<DocumentsCubit>().createFolder(edit.name, style: edit.style);
    if (failure != null && mounted) showFailure(context, failure);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DocumentsCubit, DocumentsState>(
      listenWhen: (a, b) => b.status == LoadStatus.failed && a.failure != b.failure,
      listener: (context, s) => showFailure(context, s.failure!),
      builder: (context, state) {
        if (state.status == LoadStatus.loading) return const Center(child: CircularProgressIndicator());
        if (state.documents.isEmpty && state.folders.isEmpty) return const _EmptyState();

        final q = _query.trim().toLowerCase();
        final searching = q.isNotEmpty;
        final tags = state.allTags;
        // A tag nobody uses any more (its documents were deleted or retagged) stops filtering.
        final tag = tags.any((t) => t.toLowerCase() == _tag?.toLowerCase()) ? _tag : null;
        // A search or a tag looks across all folders.
        final filtering = searching || tag != null;
        final folders = _favoritesOnly ? state.favoriteFolders : state.folders;
        var docs = searching ? state.searchDocuments(q) : (tag != null ? state.openSorted : (_favoritesOnly ? state.favoriteDocuments : state.inFolder(null)));
        if (_favoritesOnly) docs = docs.where((d) => d.favorite).toList();
        if (tag != null) docs = docs.where((d) => d.tags.any((t) => t.toLowerCase() == tag.toLowerCase())).toList();

        return ContentWidth(
          maxWidth: 1100,
          child: RefreshIndicator(
            onRefresh: context.read<DocumentsCubit>().load,
            child: CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: AppSpacing.sm),
                    child: ActiveSharesBanner(),
                  ),
                ),
                if (!filtering && !_favoritesOnly)
                  SliverToBoxAdapter(
                    child: ExpiringBanner(documents: state.documents, onOpen: (d) => openDocument(context, d)),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
                    child: TextField(
                      controller: _search,
                      onChanged: (v) {
                        setState(() => _query = v);
                        _textDebounce?.cancel();
                        // Searching inside recognised text touches the database, so wait for a pause in typing.
                        _textDebounce = Timer(const Duration(milliseconds: 300), () {
                          if (mounted) context.read<DocumentsCubit>().searchInText(v);
                        });
                      },
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: tr('Search documents'),
                        prefixIcon: const Icon(AppIcons.search, size: 20, color: AppColors.inkMuted),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(AppIcons.close, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _search.clear();
                                    _query = '';
                                  });
                                  context.read<DocumentsCubit>().searchInText('');
                                },
                              ),
                      ),
                    ),
                  ),
                ),
                if (!filtering && !_favoritesOnly) const SliverToBoxAdapter(child: _QuickActions()),
                // All, Favourites and the tags share one row that scrolls sideways, so the filters take a single line.
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                      child: Row(
                        children: [
                          _FilterPill(label: 'All', selected: !_favoritesOnly, onSelected: () => setState(() => _favoritesOnly = false)),
                          const SizedBox(width: AppSpacing.sm),
                          _FilterPill(
                            icon: AppIcons.star,
                            label: 'Favourites',
                            selected: _favoritesOnly,
                            onSelected: () => setState(() => _favoritesOnly = true),
                          ),
                          for (final t in tags)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                              child: _FilterPill(
                                key: ValueKey('tag-filter-${t.toLowerCase()}'),
                                label: t,
                                translate: false,
                                selected: tag?.toLowerCase() == t.toLowerCase(),
                                onSelected: () => setState(() => _tag = tag?.toLowerCase() == t.toLowerCase() ? null : t),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!filtering) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(
                      title: _favoritesOnly ? 'Favourite folders (${folders.length})' : 'Folders (${folders.length})',
                      trailing: IconButton(tooltip: tr('New folder'), icon: const Icon(AppIcons.add, size: 22), onPressed: _newFolder),
                    ),
                  ),
                  if (folders.isEmpty && _favoritesOnly)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                        child: Text('No favourite folders. Use a folder\'s menu to add one.', style: TextStyle(color: AppColors.inkMuted)),
                      ),
                    )
                  else if (folders.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                        child: OutlinedButton.icon(
                          onPressed: _newFolder,
                          icon: const Icon(AppIcons.emptyDocs, size: 18),
                          label: const Text('Create a folder'),
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 190,
                          mainAxisExtent: 112,
                          crossAxisSpacing: AppSpacing.sm + 4,
                          mainAxisSpacing: AppSpacing.sm + 4,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (_, i) => _FolderCard(folder: folders[i], count: state.countIn(folders[i].id)),
                          childCount: folders.length,
                        ),
                      ),
                    ),
                ],
                SliverToBoxAdapter(
                  child: _SectionHeader(
                    title: filtering
                        ? '${docs.length} result${docs.length == 1 ? '' : 's'}${tag == null ? '' : ' tagged $tag'}'
                        : (_favoritesOnly ? 'Favourite documents (${docs.length})' : 'Documents (${docs.length})'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PopupMenuButton<DocumentSort>(
                          tooltip: tr('Sort'),
                          icon: const Icon(AppIcons.quality, size: 20, color: AppColors.inkMuted),
                          initialValue: state.sort,
                          onSelected: context.read<DocumentsCubit>().setSort,
                          itemBuilder: (_) => [for (final s in DocumentSort.values) PopupMenuItem(value: s, child: Text(s.label))],
                        ),
                        IconButton(
                          tooltip: state.gridView ? 'List view' : 'Grid view',
                          icon: Icon(state.gridView ? AppIcons.library : AppIcons.document, size: 20, color: AppColors.inkMuted),
                          onPressed: context.read<DocumentsCubit>().toggleView,
                        ),
                      ],
                    ),
                  ),
                ),
                if (docs.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Center(
                        child: Text(
                          filtering
                              ? 'No documents match'
                              : (_favoritesOnly ? 'No favourites yet. Open a document\'s menu, then More, then Add to favourites.' : 'No documents here yet'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.inkMuted),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, 0, AppSpacing.md, 96),
                    sliver: DocumentsCollection(documents: docs, gridView: state.gridView),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, AppSpacing.sm, AppSpacing.sm, 0),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// A filter that is either on or off, in one calm style: white with a thin border, soft blue when chosen.
class _FilterPill extends StatelessWidget {
  const _FilterPill({super.key, required this.label, required this.selected, required this.onSelected, this.icon, this.translate = true});
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  /// Tags are the person's own words and are shown as typed.
  final bool translate;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primaryDark : AppColors.ink;
    return ChoiceChip(
      avatar: icon == null ? null : Icon(icon, size: 16, color: selected ? AppColors.primary : AppColors.inkMuted),
      label: translate
          ? Text(label)
          : Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w600, color: color),
            ),
      selected: selected,
      backgroundColor: Colors.white,
      selectedColor: AppColors.primarySoft,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      labelStyle: TextStyle(fontWeight: FontWeight.w600, color: color),
      onSelected: (_) => onSelected(),
    );
  }
}

/// The four things people do most, in one tidy card.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final actions = <(IconData, String, void Function())>[
      (AppIcons.camera, 'Scan', () => startScan(context)),
      (AppIcons.gallery, 'Import images', () => startImport(context)),
      (AppIcons.signature, 'Signature', () => context.push('/signature')),
      (AppIcons.combine, 'Combine files', () => startCombineFiles(context)),
    ];
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
      child: DecoratedBox(
        key: const ValueKey('quick-actions'),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2, horizontal: AppSpacing.xs),
          child: Row(
            children: [
              for (final (icon, label, open) in actions)
                Expanded(
                  child: InkWell(
                    key: ValueKey('quick-$label'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: open,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                            child: Icon(icon, size: 22, color: AppColors.primary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            label,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, height: 1.15, fontWeight: FontWeight.w600, color: AppColors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _FolderAction { rename, favorite, lock, delete }

class _FolderCard extends StatelessWidget {
  const _FolderCard({required this.folder, required this.count});
  final Folder folder;
  final int count;

  Future<void> _action(BuildContext context, _FolderAction action) async {
    final cubit = context.read<DocumentsCubit>();
    if (folder.locked && !await confirmOwner(context, 'Unlock "${folder.name}"', allowIfUnavailable: true)) return;
    if (!context.mounted) return;
    switch (action) {
      case _FolderAction.favorite:
        final f = await cubit.setFolderFlags(folder.id, favorite: !folder.favorite);
        if (f != null && context.mounted) showFailure(context, f);
      case _FolderAction.lock:
        if (!folder.locked && !await confirmOwner(context, 'Lock "${folder.name}"')) return;
        if (!context.mounted) return;
        final f = await cubit.setFolderFlags(folder.id, locked: !folder.locked);
        if (!context.mounted) return;
        if (f != null) {
          showFailure(context, f);
        } else {
          showMessage(context, folder.locked ? 'Folder unlocked' : 'Folder locked. Opening it now needs your phone lock.');
        }
      case _FolderAction.rename:
        final edit = await showFolderEditor(context, title: 'Edit folder', folder: folder);
        if (edit == null) return;
        final f = await cubit.editFolder(folder.id, name: edit.name, style: edit.style);
        if (f != null && context.mounted) showFailure(context, f);
      case _FolderAction.delete:
        final ok = await confirmDestructive(
          context,
          title: 'Delete folder?',
          message: 'Documents inside "${folder.name}" are kept and moved back to the main list.',
        );
        if (!ok || !context.mounted) return;
        final f = await cubit.deleteFolder(folder.id);
        if (f != null && context.mounted) showFailure(context, f);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: () async {
          if (folder.locked && !await confirmOwner(context, 'Unlock "${folder.name}"', allowIfUnavailable: true)) return;
          if (!context.mounted) return;
          await context.push('/folder/${folder.id}');
          if (context.mounted) context.read<DocumentsCubit>().load();
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.md - 2, AppSpacing.md - 2, AppSpacing.sm, AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FolderBadge.of(folder, size: 40),
                    const Spacer(),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            folder.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                        ),
                        if (folder.favorite)
                          const Padding(
                            padding: EdgeInsetsDirectional.only(start: 4),
                            child: Icon(AppIcons.star, size: 13, color: AppColors.warning),
                          ),
                      ],
                    ),
                    Text('$count item${count == 1 ? '' : 's'}', style: const TextStyle(color: AppColors.inkMuted, fontSize: 12)),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 0,
              child: SizedBox(
                width: 32,
                height: 32,
                child: PopupMenuButton<_FolderAction>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(AppIcons.more, size: 18, color: AppColors.inkMuted),
                  onSelected: (a) => _action(context, a),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: _FolderAction.rename, child: Text('Edit name and icon')),
                    PopupMenuItem(value: _FolderAction.favorite, child: Text(folder.favorite ? 'Remove from favourites' : 'Add to favourites')),
                    PopupMenuItem(value: _FolderAction.lock, child: Text(folder.locked ? 'Unlock folder' : 'Lock folder')),
                    const PopupMenuItem(
                      value: _FolderAction.delete,
                      child: Text('Delete', style: TextStyle(color: AppColors.danger)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
              child: const Icon(AppIcons.emptyDocs, size: 44, color: AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text('No documents yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Scan a document or import images.\nEverything stays on this device.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.inkMuted, height: 1.4),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(220, 48)),
              onPressed: () => startScan(context),
              icon: const Icon(AppIcons.camera, size: 20),
              label: const Text('Scan a document'),
            ),
            const SizedBox(height: AppSpacing.sm + 4),
            TextButton.icon(onPressed: () => startImport(context), icon: const Icon(AppIcons.gallery, size: 20), label: const Text('Import images')),
          ],
        ),
      ),
    );
  }
}
