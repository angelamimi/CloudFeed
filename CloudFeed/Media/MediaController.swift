//
//  MediaController.swift
//  CloudFeed
//
//  Created by Angela Jarosz on 3/11/23.
//  Copyright © 2023 Angela Jarosz. All rights reserved.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License
//  along with this program.  If not, see <http://www.gnu.org/licenses/>.
//

import NextcloudKit
import os.log
import UIKit

class MediaController: CollectionController {

    var viewModel: MediaViewModel!
    var viewImageOcId: String?

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: MediaController.self)
    )

    override func viewDidLoad() {
        super.viewDidLoad()

        title = Strings.MediaNavTitle

        collectionView?.delegate = self
        tableView?.delegate = self

        let type = viewModel.getSocialType()
        compactMode = type == Global.shared.layoutSocialTypeCompact
        viewModel.metadataVisible = compactMode == false

        initView()

        initTitle(allowEdit: false, allowSelect: tableMode == false, layoutType: viewModel.getLayoutType())

        navigationItem.largeTitleDisplayMode = .always
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        setTitle()
    }

    override func viewWillDisappear(_ animated: Bool) {
        tableCleanup()
        viewModel.cancel()
    }

    override func viewDidAppear(_ animated: Bool) {
        refreshVisibleItems()
        syncMedia()

        viewModel.cleanupFileCache()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        //make sure filter controller sheet is centered
        if presentedViewController != nil && presentedViewController is FilterController {
            presentedViewController?.popoverPresentationController?.sourceRect = CGRect(origin: .zero, size: size)
        }
    }

    /*override func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        super.scrollViewDidEndDragging(scrollView, willDecelerate: decelerate)
        if !decelerate {
            refreshVisibleItems()
        }
    }*/

    override func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        super.scrollViewDidEndDecelerating(scrollView)
        refreshVisibleItems()
    }

    override func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        super.scrollViewDidEndScrollingAnimation(scrollView)
        refreshVisibleItems()
    }

    func mediaPathChanged() {
        reload()
    }

    func sync() {
        syncMedia()
    }

    public func reload() {
        clear()
        collectionView.isHidden = true
        tableView.isHidden = true
        syncMedia()
    }

    public func setViewImage(ocId: String) {
        viewImageOcId = ocId
    }

    public func clear() {

        viewModel?.clearCache()

        if tableMode {
            viewModel?.resetDataSource()
        } else {
            scrollToTop(false)
            viewModel?.resetDataSource(completion: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.setTitle("")
                }
            })
        }
    }

    public func scrollToMetadata(metadata: Metadata) {

        if let indexPath = viewModel.getIndexPathForMetadata(metadata: metadata) {
            //only scroll to item if not visible already
            if tableMode {
                if tableView.indexPathsForVisibleRows?.contains(indexPath) == false {
                    tableView.scrollToRow(at: indexPath, at: .middle, animated: false)
                    viewModel.pauseLoading = false
                }
            } else {
                if collectionView.indexPathsForVisibleItems.contains(indexPath) == false {
                    collectionView.scrollToItem(at: indexPath, at: .top, animated: false)
                    viewModel.pauseLoading = false
                }
            }
        }
    }

    func shareComplete() {
        reset()
        setTitle()
    }

    func setTableMode() {
        tableMode = viewModel.getCollectionType() == Global.shared.layoutCollectionSocial
        viewModel.tableMode = tableMode
    }

    override func resetFilter() {
        super.resetFilter()
        initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
    }

    override func select() {
        if viewModel.currentItemCount() > 0 {
            titleBeginSelect()
            isEditing = true
            collectionView.allowsMultipleSelection = true
            reloadSection()
        }
    }

    override func updateMediaType(_ type: Global.FilterType) {
        if tableMode {
            tableCleanup()
        }
        filterType = type
        clear()
        syncMedia()
    }

    override func updateLayout(_ layout: String) {
        viewModel.updateLayoutType(layout)
        initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
        updateLayoutType(layout)
        setTitle()
    }

    override func zoomInGrid() {
        if viewModel.currentItemCount() > 0 {
            zoomIn()
        }
    }

    override func zoomOutGrid() {
        if viewModel.currentItemCount() > 0 {
            zoomOut()
        }
    }

    override func filter() {
        if tableMode {
            tableCleanup()
        }
        viewModel.showFilter(filterable: self, from: filterFromDate, to: filterToDate)
    }

    override func edit() {
        if viewModel.currentItemCount() > 0 {
            titleBeginEdit()
            isEditing = true
            collectionView.allowsMultipleSelection = true
            reloadSection()
        }
    }

    override func endEdit() {
        initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
        setTitle()

        bulkSelect()
    }

    override func setMediaDirectory() {
        if tableMode {
            tableCleanup()
        }
        viewModel.showPicker()
    }

    override func cancel() {
        reset()
        initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
        setTitle()
    }

    override func resetEdit() {
        initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
        setTitle()
    }

    override func setMetadataVisibility(_ visible: Bool) {
        let type = visible ? Global.shared.layoutSocialTypeExpanded : Global.shared.layoutSocialTypeCompact
        viewModel.updateSocialType(type)
        viewModel.metadataVisible = visible

        for index in 0...tableView.numberOfRows(inSection: 0) {
            if let cell = tableView.cellForRow(at: IndexPath(item: index, section: 0)) as? TableCell {
                cell.setInfoVisibility(visible)
            }
        }

        refreshVisibleItems()
    }

    override func switchToGrid() {

        viewModel.cancel()

        tableCleanup()

        viewModel.resetDataSource()

        viewModel.updateCollectionType(Global.shared.layoutCollectionGrid)
        tableMode = false

        setTitle("")

        initView()
        fetch()
    }

    override func switchToSocial() {

        viewModel.cancel()

        viewModel.resetDataSource()

        viewModel.updateCollectionType(Global.shared.layoutCollectionSocial)
        tableMode = true

        setTitle("")

        let type = viewModel.getSocialType()
        compactMode = type == Global.shared.layoutSocialTypeCompact

        initView()
        fetch()
    }

    override func handleTableLongPress(gesture: UILongPressGestureRecognizer) {

        if gesture.state == .ended || gesture.state == .cancelled {

            let touchPoint = gesture.location(in: tableView)

            if let indexPath = tableView.indexPathForRow(at: touchPoint),
               let cell = tableView.cellForRow(at: indexPath) as? TableCell,
               let metadata = viewModel.getItemAtIndexPath(indexPath) {

                DispatchQueue.main.async {
                    if metadata.livePhoto {
                        cell.stopLiveVideo()
                        cell.livePhotoImageView.isHidden = false
                    }
                }
            }

        } else if gesture.state == .began {

            let touchPoint = gesture.location(in: tableView)

            if let indexPath = tableView.indexPathForRow(at: touchPoint),
               let cell = tableView.cellForRow(at: indexPath) as? TableCell,
               let metadata = viewModel.getItemAtIndexPath(indexPath) {

                if metadata.livePhoto {
                    handleLongPressLivePhoto(metadata, cell)
                }
            }
        }
    }

    private func handleLongPressLivePhoto(_ metadata: Metadata, _ cell: TableCell) {

        cell.activityIndicator.isHidden = false

        guard let account = Environment.current.currentUser?.account else { return }
        viewModel.handleLivePhoto(metadata: metadata, account: account)
    }

    private func playVideo(_ url: URL, _ cell: TableCell) {
        cell.playVideo(url)
    }

    private func playLiveVideo(_ videoMetadata: Metadata, _ cell: TableCell) {
        if viewModel.fileExists(videoMetadata) == true,
           let path = viewModel.getCachePath(videoMetadata.ocId, videoMetadata.fileNameView) {
            cell.playLiveVideo(URL(fileURLWithPath: path))
        }
    }

    private func fetch() {

        viewModel.cancelLoads()
        viewModel.clearCache()

        syncMedia()
    }

    private func initView() {

        setTableMode()

        if tableMode {
            registerTableCell()
            initTitle(allowEdit: false, allowSelect: false, layoutType: "")
            collectionView.isHidden = true
            viewModel.initDataSource(tableView: tableView)
            initTableView()
            tableView.isPrefetchingEnabled = true
            tableView.prefetchDataSource = self
            tableView.selfSizingInvalidation = .enabledIncludingConstraints
        } else {
            registerCollectionCell("MainCollectionViewCell")
            initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
            tableView.isHidden = true
            viewModel.initDataSource(collectionView: collectionView)
            initCollectionView(layoutType: viewModel.getLayoutType(), columnCount: viewModel.getColumnCount())
        }
    }

    private func refreshVisibleItems() {

        let visibleIndexPaths: [IndexPath]?

        if tableMode {
            visibleIndexPaths = tableView.indexPathsForVisibleRows
        } else {
            visibleIndexPaths = collectionView.indexPathsForVisibleItems
        }

        if let indexPaths = visibleIndexPaths, indexPaths.count > 0 {
            viewModel.refreshItems(indexPaths)
        }
    }

    private func syncMedia() {
        performSync()
    }

    private func performSync() {

        if collectionView.isHidden && tableView.isHidden {
            hideActivityIndicator()
            emptyView.setup(imageSystemName: "arrow.up.arrow.down", title: Strings.MediaEmptySyncingTitle, description: "", ellipsis: true)
        } else if !isRefreshing() {
            showActivityIndicator()
        }

        if let from = filterFromDate, let to = filterToDate {
            viewModel.sync(type: filterType, fromDate: from, toDate: to)
        } else {
            viewModel.sync(type: filterType, fromDate: .distantPast, toDate: .distantFuture)
        }
    }

    private func performFilter(from: Date, to: Date) {

        if collectionView.isHidden && tableView.isHidden {
            let formatter = DateIntervalFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .none
            let description = formatter.string(from: from, to: to)
            emptyView.setup(imageSystemName: "line.3.horizontal.decrease", title: Strings.MediaEmptyFilteringTitle, description: description, ellipsis: true)
        }

        viewModel.filter(type: filterType, fromDate: from, toDate: to)
    }

    private func openViewer(indexPath: IndexPath) {

        let metadata = viewModel.getItemAtIndexPath(indexPath)

        guard metadata != nil && (metadata!.classFile == NKTypeClassFile.image.rawValue
                || metadata!.classFile == NKTypeClassFile.audio.rawValue
                || metadata!.classFile == NKTypeClassFile.video.rawValue) else { return }

        let metadatas = viewModel.getItems()
        viewModel.showViewerPager(currentIndex: indexPath.item, metadatas: metadatas)
    }

    func openViewer(ocId: String) {
        Task { [weak self] in
            if let metadata = await self?.viewModel.getMetadataFromOcId(ocId) {
                self?.viewModel.showViewerPager(currentIndex: 0, metadatas: [metadata])
            }
        }
    }

    private func shareMenuAction(metadata: Metadata) -> UIAction {
        return UIAction(title: Strings.ShareAction, image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in
            self?.share([metadata])
        }
    }

    private func favoriteMenuAction(metadata: Metadata) -> UIAction {

        if metadata.favorite {
            return UIAction(title: Strings.FavRemove, image: UIImage(systemName: "star.slash")) { [weak self] _ in
                self?.toggleFavorite(metadata: metadata)
            }
        } else {
            return UIAction(title: Strings.FavAdd, image: UIImage(systemName: "star")) { [weak self] _ in
                self?.toggleFavorite(metadata: metadata)
            }
        }
    }

    private func toggleFavorite(metadata: Metadata) {
        showActivityIndicator()
        viewModel.toggleFavorite(metadata: metadata)
    }

    private func displayResults() {
        if hasFilter() {
            displayResults(imageSystemName: "photo", emptyViewTitle: Strings.MediaEmptyFilterTitle, emptyViewDescription: Strings.MediaEmptyFilterDescription)
        } else {
            displayResults(imageSystemName: "photo", emptyViewTitle: Strings.MediaEmptyTitle, emptyViewDescription: Strings.MediaEmptyDescription)
        }
    }

    private func share(_ metadatas: [Metadata]) {
        viewModel.share(metadatas: metadatas)
    }

    private func reloadSection() {
        viewModel.reload()
    }

    private func bulkSelect() {
        guard let indexPaths = collectionView.indexPathsForSelectedItems else { return }
        viewModel.share(indexPaths: indexPaths)
    }

    private func reset() {

        collectionView?.indexPathsForSelectedItems?.forEach { [weak self] in
            self?.collectionView?.deselectItem(at: $0, animated: false)
        }

        isEditing = false
        collectionView?.allowsMultipleSelection = false
        reloadSection()
    }

    private func tableCleanup() {
        for visibleCell in tableView.visibleCells {
            if let cell = visibleCell as? TableCell {
                cell.stopVideo()
            }
        }
    }
}

extension MediaController: CollectionDelegate {

    func enteringForeground() {
        syncMedia()
    }

    func columnCountChanged(columnCount: Int) {
        viewModel.saveColumnCount(columnCount)
        refreshVisibleItems()
    }

    func scrollSpeedChanged(scrolling: Bool) {
        viewModel.pauseLoading = scrolling

        if scrolling {
            viewModel.cancelLoads()
        }
    }

    func refresh() {
        if let fromDate = filterFromDate, let toDate = filterToDate {
            performFilter(from: fromDate, to: toDate)
        } else {
            performSync()
        }
    }

    func setTitle() {

        if tableMode && navigationController?.navigationBar.prefersLargeTitles == true {

            navigationController?.navigationBar.prefersLargeTitles = false
            navigationController?.navigationBar.sizeToFit()
            navigationController?.view.setNeedsLayout()
            navigationController?.view.layoutIfNeeded()

        } else if !tableMode {

            let visibleIndexes = collectionView?.indexPathsForVisibleItems.sorted(by: { $0.row < $1.row })
            guard let indexPath = visibleIndexes?.first else {
                setTitle("")
                return
            }

            if let metadata = viewModel.getItemAtIndexPath(indexPath) {
                setTitle(getFormattedDate(metadata.date))
            } else {
                setTitle("")
            }
        }
    }

    func sizeAtIndexPath(indexPath: IndexPath) -> CGSize {

        guard let metadata = viewModel.getItemAtIndexPath(indexPath) else {
            return CGSize.zero
        }

        return calculateItemSize(width: metadata.width, height: metadata.height)
    }
}

extension MediaController: MediaDelegate {

    func syncing() {
        if isRefreshing() {
            hideActivityIndicator()
        } else {
            showActivityIndicator()
        }
    }

    func syncComplete(count: Int) {

        hideActivityIndicator()

        if count == 0 {
            displayResults()
        }
    }

    func videoSelected() {
        //Hack. iOS 26 and above. Setting background color to match viewer background when video is selected.
        //Background color is returned to system in appear
        collectionView?.backgroundColor = .black
    }

    func dataSourceUpdated() {
        displayResults()
        refreshVisibleItems()
    }

    func favoriteUpdated(error: Bool) {
        hideActivityIndicator()
    }

    func searchResultReceived(resultItemCount: Int?, retry: Bool) {

        if resultItemCount == nil {
            if retry {
                syncMedia()
            }
            displayResults()
        }

        endRefreshing()

        if let ocId = viewImageOcId {
            viewImageOcId = nil //app launched via selecting image from widget. reset.
            openViewer(ocId: ocId)
        }
    }

    func selectCellUpdated(cell: CollectionViewCell, indexPath: IndexPath) {
        if isEditing {
            if collectionView.indexPathsForSelectedItems?.firstIndex(of: indexPath) != nil {
                cell.selected(true, removal: false)
            } else {
                cell.selected(false, removal: false)
            }
        }
    }

    func videoPlay(indexPath: IndexPath) {

        tableCleanup()

        if let metadata = viewModel.getItemAtIndexPath(indexPath) {
            viewModel.loadVideoURL(metadata: metadata)
        }
    }

    func loadVideoFromUrl(metadata: Metadata, url: URL?) {

        if let videoUrl = url,
            let indexPath = viewModel.getIndexPathForMetadata(metadata: metadata),
            let cell = tableView.cellForRow(at: indexPath) as? TableCell {
            cell.playVideo(videoUrl)
        }
    }

    func liveLoadComplete(videoMetadata: Metadata, indexPath: IndexPath) {
        if let cell = tableView.cellForRow(at: indexPath) as? TableCell {
            playLiveVideo(videoMetadata, cell)
        }
    }

    func liveLoadError(metadata: Metadata) {
        if let indexPath = viewModel.getIndexPathForMetadata(metadata: metadata),
           let cell = tableView.cellForRow(at: indexPath) as? TableCell {
            cell.activityIndicator.isHidden = true
        }
    }
}

extension MediaController: UITableViewDelegate {

    func tableView(_ tableView: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if let current = cell as? TableCell {
            current.stopVideo()
            current.stopLiveVideo()
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {

        tableCleanup()

        tableView.deselectRow(at: indexPath, animated: false)
        openViewer(indexPath: indexPath)
    }
}

extension MediaController: UITableViewDataSourcePrefetching {

    func tableView(_ tableView: UITableView, prefetchRowsAt indexPaths: [IndexPath]) {
        viewModel.prefetch(indexPaths: indexPaths)
    }

    func tableView(_ tableView: UITableView, cancelPrefetchingForRowsAt indexPaths: [IndexPath]) {
        viewModel.cancel(indexPaths: indexPaths)
    }
}

extension MediaController: UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if isEditing {
            if let cell = collectionView.cellForItem(at: indexPath) as? CollectionViewCell {
                cell.selected(true, removal: false)
            }
        } else {
            collectionView.deselectItem(at: indexPath, animated: false)
            openViewer(indexPath: indexPath)
        }
    }

    func collectionView(_ collectionView: UICollectionView, didDeselectItemAt indexPath: IndexPath) {
        if isEditing {
            if let cell = collectionView.cellForItem(at: indexPath) as? CollectionViewCell {
                cell.selected(false, removal: false)
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemsAt indexPaths: [IndexPath], point: CGPoint) -> UIContextMenuConfiguration? {

        guard let indexPath = indexPaths.first, let cell = collectionView.cellForItem(at: indexPath) as? CollectionViewCell else { return nil }
        guard let image = cell.imageView.image else { return nil }
        guard let metadata = viewModel.getItemAtIndexPath(indexPath) else { return nil }

        let previewController = viewModel.getPreviewController(metadata: metadata)

        previewController.preferredContentSize = image.size

        let config = UIContextMenuConfiguration(identifier: indexPath as NSCopying, previewProvider: { previewController }, actionProvider: { [weak self] _ in
            if let favorite = self?.favoriteMenuAction(metadata: metadata),
               let share = self?.shareMenuAction(metadata: metadata) {
                return UIMenu(title: "", options: .displayInline, children: [favorite, share])
            } else {
                return .init(children: [])
            }
        })

        return config
    }

    func collectionView(_ collectionView: UICollectionView, willPerformPreviewActionForMenuWith configuration: UIContextMenuConfiguration, animator: UIContextMenuInteractionCommitAnimating) {

        animator.addCompletion { [weak self] in
            if let indexPath = configuration.identifier as? IndexPath {
                self?.openViewer(indexPath: indexPath)
            }
        }
    }
}

extension MediaController: Filterable {

    func filter(from: Date, to: Date) {

        viewModel.dismissFilter()

        if to < from {
            viewModel.showInvalidFilterError()
        } else {

            filterToDate = to
            filterFromDate = from

            clear()

            tableView.isHidden = true
            collectionView.isHidden = true

            performFilter(from: from, to: to)

            initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())
        }
    }

    func removeFilter() {

        viewModel.dismissFilter()

        filterToDate = nil
        filterFromDate = nil

        initTitle(allowEdit: false, allowSelect: true, layoutType: viewModel.getLayoutType())

        scrollToTop(false)
        setTitle("")
        viewModel.resetDataSource()

        tableView.isHidden = true
        collectionView.isHidden = true

        performSync()
    }
}
