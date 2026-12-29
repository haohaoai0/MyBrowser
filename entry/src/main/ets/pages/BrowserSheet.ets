import { BrowserState, BookmarkItem, HistoryItem, TabItem, MenuItem, DownloadItem, DownloadStatus, ShortcutItem, DEFAULT_SHORTCUTS } from './BrowserState';
import { PRESET_COLORS, ThemeColorItem } from './ThemeColor';
import { BrowserStorage } from './BrowserStorage';
import { shareWebPage } from './BrowserShare';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { common } from '@kit.AbilityKit';
import { hdsEffect } from '@kit.UIDesignKit';
import { url } from '@kit.ArkTS';
import { mediaquery, display } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';

// =====================================================
// 触发机制说明：
// 父组件持有 @State menuTrigger: boolean 等触发器
// 点按钮时 toggle 该值（true→false 或 false→true）
// @Prop @Watch('onTrigger') 监听到变化后立即执行 onTrigger()
// onTrigger() 里把本地 @State isShow = true，弹窗即刻弹出
// =====================================================

// =====================================================
// 菜单 Sheet
// =====================================================
@Component
export struct MenuSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  onOpenBookmark: () => void = () => {};
  onOpenHistory: () => void = () => {};
  onOpenUa: () => void = () => {};
  onOpenDownload: () => void = () => {};
  onOpenSearch: () => void = () => {};
  onAddShortcut: () => void = () => {};
  onOpenCookie: () => void = () => {};
  context: common.UIAbilityContext | null = null;

  onTrigger() { this.isShow = true; }

  close() {
    this.isShow = false;
    this.state.isMenuSheetShow = false;
  }

  @Builder
  sheetContent() {
    List({ space: 12 }) {
      ListItem() { this.section(this.group1()) }
      ListItem() { this.section(this.group2()) }
      ListItem() { this.section(this.group3()) }
    }
    .scrollBar(BarState.Off).width('100%').layoutWeight(1)
    .padding({ top: 8, bottom: 32 })
    .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
  }

  group1(): MenuItem[] {
    const alreadyAdded = this.state.shortcuts.some(s => s.url === this.state.currentUrl);
    return [
      {
        icon: this.state.isBookmarked ? $r('sys.symbol.star_fill') : $r('sys.symbol.star'),
        label: this.state.isBookmarked ? '已收藏当前页' : '收藏当前页',
        action: () => { this.state.toggleBookmark(); BrowserStorage.saveBookmarks(this.state); this.close(); }
      } as MenuItem,
      {
        icon: alreadyAdded ? $r('sys.symbol.checkmark_square') : $r('sys.symbol.square_grid_2x2'),
        label: alreadyAdded ? '已在快捷访问' : '添加到快捷访问',
        action: () => {
          if (!alreadyAdded) {
            const item = new ShortcutItem();
            item.id = Date.now();
            item.name = this.state.pageTitle || this.state.currentUrl;
            item.url = this.state.currentUrl;
            this.state.shortcuts.push(item);
            BrowserStorage.saveShortcuts(this.state);
          }
          this.close();
        }
      } as MenuItem,
      {
        icon: $r('sys.symbol.arrow_clockwise'), label: '刷新页面',
        action: () => { try { this.state.controller.refresh(); } catch (_) {} this.close(); }
      } as MenuItem,
      {
        icon: $r('sys.symbol.share'), label: '分享',
        action: () => {
          this.close();
          if (this.context) {
            shareWebPage(this.context, this.state.currentUrl, this.state.pageTitle);
          }
        }
      } as MenuItem,
    ];
  }

  group2(): MenuItem[] {
    return [
      {
        icon: $r('sys.symbol.book'), label: '书签',
        action: () => { this.close(); this.onOpenBookmark(); }
      } as MenuItem,
      {
        icon: $r('sys.symbol.clock'), label: '历史记录',
        action: () => { this.close(); this.onOpenHistory(); }
      } as MenuItem,
      {
        icon: $r('sys.symbol.arrow_down_circle'), label: '下载管理',
        action: () => { this.close(); this.onOpenDownload(); }
      } as MenuItem,
      {
        icon: $r('sys.symbol.magnifyingglass'), label: '搜索引擎',
        action: () => { this.close(); this.onOpenSearch(); }
      } as MenuItem,
      // group2 加一项：
      {
        icon: $r('sys.symbol.cookie_slash'),
        label: 'Cookie 管理',
        action: () => { this.close(); this.onOpenCookie(); }
      } as MenuItem,
    ];
  }

  group3(): MenuItem[] {
    return [
      {
        icon: $r('sys.symbol.plus_square'), label: '新建标签页',
        action: () => { this.close(); this.state.addNewTab(); this.state.pathStack.pop(); }
      } as MenuItem,
      {
        icon: $r('sys.symbol.moon'),
        label: '深色模式',
        action: () => {
          this.close();
          AlertDialog.show({
            title: '深色模式',
            message: '请选择深色模式设置',
            buttons: [
              {
                value: this.state.darkModeOption === 0 ? '✓ 跟随系统' : '跟随系统',
                action: () => { this.state.darkModeOption = 0; this.state.darkMode = false; BrowserStorage.saveTheme(this.state); }
              },
              {
                value: this.state.darkModeOption === 1 ? '✓ 开启' : '开启',
                action: () => { this.state.darkModeOption = 1; this.state.darkMode = true; BrowserStorage.saveTheme(this.state); }
              },
              {
                value: this.state.darkModeOption === 2 ? '✓ 关闭' : '关闭',
                action: () => { this.state.darkModeOption = 2; this.state.darkMode = false; BrowserStorage.saveTheme(this.state); }
              }
            ]
          });
        }
      } as MenuItem,
      {
        icon: $r('sys.symbol.network_acceleration'),
        label: 'User-Agent',
        action: () => { this.close(); this.onOpenUa(); }
      } as MenuItem,
    ];
  }

  @Builder
  section(items: MenuItem[]) {
    Column() {
      ForEach(items, (item: MenuItem, idx: number) => {
        Row() {
          Button({ type: ButtonType.Circle, stateEffect: false }) {
            SymbolGlyph(item.icon).fontSize(20).fontColor([this.state.accentColor])
              .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          }
          .width(40).height(40).backgroundColor(this.state.iconBgColor).margin({ right: 14 })
          Text(item.label).fontSize(16).fontColor($r('sys.color.ohos_id_color_text_primary')).layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14)
            .fontColor([$r('sys.color.ohos_id_color_text_tertiary')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
        }
        .width('100%').height(56).padding({ left: 16, right: 16 }).onClick(item.action)
        .visualEffect(new hdsEffect.HdsEffectBuilder()
          .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
          .buildEffect())
        if (idx < items.length - 1) {
          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 70 })
        }
      })
    }
    .backgroundColor($r('sys.color.ohos_id_color_background')).borderRadius(16)
    .margin({ left: 16, right: 16 }).clip(true)
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '菜单' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 标签页 Sheet
// =====================================================
@Component
export struct TabsSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;

  onTrigger() { this.isShow = true; }

  close() {
    this.isShow = false;
    this.state.isTabsSheetShow = false;
  }

  @Builder
  sheetContent() {
    Column() {
      Row() {
        Text('标签页').fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor($r('sys.color.ohos_id_color_text_primary')).layoutWeight(1)
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.plus')).fontSize(18).fontColor([this.state.accentColor])
            .renderingStrategy(SymbolRenderingStrategy.SINGLE)
        }
        .width(36).height(36).backgroundColor($r('sys.color.comp_background_tertiary'))
        .onClick(() => { this.close(); this.state.addNewTab(); this.state.pathStack.pop(); })
        .visualEffect(new hdsEffect.HdsEffectBuilder()
          .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
          .buildEffect())
      }
      .width('100%').height(52).padding({ left: 20, right: 16 }).alignItems(VerticalAlign.Center)

      List({ space: 10 }) {
        Repeat<TabItem>(this.state.browserTabs).each((tab: RepeatItem<TabItem>) => {
          ListItem() {
            Row() {
              Button({ type: ButtonType.Circle, stateEffect: false }) {
                SymbolGlyph($r('sys.symbol.discover_circle_fill')).fontSize(20)
                  .fontColor([this.state.activeBrowserTabId === tab.item.id
                    ? this.state.accentColor : $r('sys.color.ohos_id_color_text_secondary')])
                  .renderingStrategy(SymbolRenderingStrategy.MULTIPLE_OPACITY)
              }
              .width(44).height(44)
              .backgroundColor(this.state.activeBrowserTabId === tab.item.id ? this.state.iconBgColor : $r('sys.color.comp_background_tertiary'))
              .margin({ right: 14 })
              Column() {
                Text(tab.item.title.length > 0 ? tab.item.title : '新标签页').fontSize(15)
                  .fontColor($r('sys.color.ohos_id_color_text_primary'))
                  .fontWeight(this.state.activeBrowserTabId === tab.item.id ? FontWeight.Medium : FontWeight.Normal)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(tab.item.url === 'about:blank' ? '空白页' : tab.item.url).fontSize(12)
                  .fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 3 })
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                SymbolGlyph($r('sys.symbol.xmark_circle_fill')).fontSize(20)
                  .fontColor([$r('sys.color.ohos_id_color_text_tertiary')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
              }
              .width(36).height(36).backgroundColor(Color.Transparent)
              .onClick(() => {
                const goHome = this.state.closeTab(tab.item.id);
                if (goHome) { this.close(); this.state.pathStack.pop(); }
              })
            }
            .width('100%').height(68).padding({ left: 16, right: 12 })
            .backgroundColor(this.state.activeBrowserTabId === tab.item.id ? this.state.selectedRowBg : $r('sys.color.ohos_id_color_background'))
            .borderRadius(16)
            .onClick(() => {
              const goHome = this.state.switchTab(tab.item.id);
              if (goHome) { this.close(); this.state.pathStack.pop(); }
            })
          }
        }).key((tab: TabItem) => tab.id.toString()).virtualScroll()
      }
      .padding({ left: 16, right: 16, bottom: 32 }).scrollBar(BarState.Off)
      .divider({ strokeWidth: 0, color: Color.Transparent }).layoutWeight(1)
      .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
    }
    .width('100%').height('100%')
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '标签页' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 书签 Sheet
// =====================================================
@Component
export struct BookmarkSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  onNavigate: (url: string) => void = () => {};

  onTrigger() { this.isShow = true; }

  close() {
    this.isShow = false;
    this.state.isBookmarkSheetShow = false;
  }

  @Builder
  sheetContent() {
    Column() {
      if (this.state.bookmarks.length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.book')).fontSize(48)
            .fontColor([$r('sys.color.ohos_id_color_text_tertiary')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
          Text('暂无书签').fontSize(15).fontColor($r('sys.color.ohos_id_color_text_secondary'))
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 0 }) {
          ForEach(this.state.bookmarks, (item: BookmarkItem) => {
            ListItem() {
              Row() {
                Button({ type: ButtonType.Circle, stateEffect: false }) {
                  SymbolGlyph($r('sys.symbol.star_fill')).fontSize(18).fontColor(['#F5A623'])
                    .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                }
                .width(40).height(40).backgroundColor($r('sys.color.comp_background_tertiary')).margin({ right: 12 })
                Column() {
                  Text(item.title).fontSize(15).fontColor($r('sys.color.ohos_id_color_text_primary'))
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.url).fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 2 })
                }
                .layoutWeight(1).alignItems(HorizontalAlign.Start)
                SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14)
                  .fontColor([$r('sys.color.ohos_id_color_text_tertiary')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
              }
              .width('100%').height(64).padding({ left: 16, right: 16 })
              .onClick(() => { this.close(); this.onNavigate(item.url); })
              .visualEffect(new hdsEffect.HdsEffectBuilder()
                .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
                .buildEffect())
            }
          })
        }
        .divider({ strokeWidth: 0.5, color: $r('sys.color.ohos_id_color_list_separator'), startMargin: 68 })
        .scrollBar(BarState.Off).layoutWeight(1)
        .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
      }
    }
    .width('100%').height('100%')
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '书签' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 历史记录 Sheet
// =====================================================
@Component
export struct HistorySheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  onNavigate: (url: string) => void = () => {};

  onTrigger() { this.isShow = true; }

  close() {
    this.isShow = false;
    this.state.isHistorySheetShow = false;
  }

  @Builder
  sheetContent() {
    Column() {
      if (this.state.history.length > 0) {
        Row() {
          Blank()
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 6 }) {
              SymbolGlyph($r('sys.symbol.trash')).fontSize(14).fontColor(['#FF6B6B'])
                .renderingStrategy(SymbolRenderingStrategy.SINGLE)
              Text('清空').fontSize(14).fontColor('#FF6B6B')
            }
          }
          .backgroundColor(Color.Transparent).height(36).padding({ left: 12, right: 16 })
          .onClick(() => { this.state.history = []; })
          .visualEffect(new hdsEffect.HdsEffectBuilder()
            .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
            .buildEffect())
        }
        .width('100%').height(44).alignItems(VerticalAlign.Center)
      }
      if (this.state.history.length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.clock')).fontSize(48)
            .fontColor([$r('sys.color.ohos_id_color_text_tertiary')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
          Text('暂无历史记录').fontSize(15).fontColor($r('sys.color.ohos_id_color_text_secondary'))
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 0 }) {
          ForEach(this.state.history, (item: HistoryItem) => {
            ListItem() {
              Row() {
                Button({ type: ButtonType.Circle, stateEffect: false }) {
                  SymbolGlyph($r('sys.symbol.clock')).fontSize(18)
                    .fontColor([$r('sys.color.ohos_id_color_text_secondary')]).renderingStrategy(SymbolRenderingStrategy.SINGLE)
                }
                .width(40).height(40).backgroundColor($r('sys.color.comp_background_tertiary')).margin({ right: 12 })
                Column() {
                  Text(item.title).fontSize(15).fontColor($r('sys.color.ohos_id_color_text_primary'))
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Row() {
                    Text(item.url).fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                    Text(item.time).fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary')).margin({ left: 8 })
                  }.margin({ top: 2 })
                }
                .layoutWeight(1).alignItems(HorizontalAlign.Start)
              }
              .width('100%').height(64).padding({ left: 16, right: 16 })
              .onClick(() => { this.close(); this.onNavigate(item.url); })
              .visualEffect(new hdsEffect.HdsEffectBuilder()
                .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
                .buildEffect())
            }
          })
        }
        .divider({ strokeWidth: 0.5, color: $r('sys.color.ohos_id_color_list_separator'), startMargin: 68 })
        .scrollBar(BarState.Off).layoutWeight(1)
        .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
      }
    }
    .width('100%').height('100%')
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '历史记录' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 颜色 & 背景 Sheet（主题色 + 主页背景图二合一）
// =====================================================


@Component
export struct ColorSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;

  // tab: 0=主题色  1=背景图片
  @State activeTab: number = 0;

  @State customHex: string = '';
  @State customHexError: string = '';

  // 宽屏设备（平板/2in1）用横向预览，手机用竖向
  @State isWideDevice: boolean = false;

  onTrigger() { this.isShow = true; }
  close() { this.isShow = false; }

  aboutToAppear() {
    try {
      const displayInfo = display.getDefaultDisplaySync();
      // 将 px 转为 vp（除以像素密度），≥600vp 视为平板/2in1
      const widthVp = displayInfo.width / displayInfo.densityPixels;
      this.isWideDevice = widthVp >= 600;
    } catch (_) {
      this.isWideDevice = false;
    }
  }

  applyCustomColor() {
    const raw = this.customHex.trim().replace(/^#+/, '');
    if (/^[0-9A-Fa-f]{6}$/.test(raw)) {
      this.state.accentColor = '#' + raw.toUpperCase();
      this.customHex = '';
      this.customHexError = '';
      BrowserStorage.saveTheme(this.state);
    } else {
      this.customHexError = '请输入有效的 6 位十六进制色值，如 FF5733';
    }
  }

  // 调用系统相册选图
  pickImage() {
    const photoPicker = new photoAccessHelper.PhotoViewPicker();
    const options: photoAccessHelper.PhotoSelectOptions = {
      MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
      maxSelectNumber: 1
    };
    photoPicker.select(options).then((result?: photoAccessHelper.PhotoSelectResult) => {
      const uri = result?.photoUris?.[0];
      if (uri) {
        // 将旧的当前图推入历史（去重，最多保留5张）
        const prev = this.state.homeBgImageUri;
        if (prev && prev !== uri) {
          let history = this.state.bgImageHistory.filter(u => u !== uri && u !== prev);
          history = [prev, ...history].slice(0, 5);
          this.state.bgImageHistory = history;
        }
        this.state.homeBgImageUri = uri;
        BrowserStorage.saveTheme(this.state);
      }
    }).catch((err: Error) => {
      console.error('pickImage failed:', err?.message ?? 'unknown error');
    });
  }

  // ---- 主题色 tab ----
  @Builder
  colorRow(items: ThemeColorItem[]) {
    Row({ space: 0 }) {
      ForEach(items, (item: ThemeColorItem) => {
        Column({ space: 5 }) {
          Stack({ alignContent: Alignment.Center }) {
            Row().width(40).height(40).borderRadius(20).backgroundColor(item.hex)
            if (this.state.accentColor === item.hex) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(18).fontColor(['#FFFFFF']).fontWeight(FontWeight.Bold)
                .renderingStrategy(SymbolRenderingStrategy.SINGLE)
            }
          }
          .width(40).height(40)
          .border({ width: this.state.accentColor === item.hex ? 2.5 : 0, color: item.hex, radius: 22 })
          .padding(this.state.accentColor === item.hex ? 2 : 0)
          Text(item.label).fontSize(11)
            .fontColor(this.state.accentColor === item.hex ? item.hex : $r('sys.color.ohos_id_color_text_tertiary'))
            .fontWeight(this.state.accentColor === item.hex ? FontWeight.Medium : FontWeight.Normal)
        }
        .alignItems(HorizontalAlign.Center).layoutWeight(1)
        .onClick(() => { this.state.accentColor = item.hex; this.customHex = ''; this.customHexError = ''; BrowserStorage.saveTheme(this.state); })
        .visualEffect(new hdsEffect.HdsEffectBuilder()
          .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
          .buildEffect())
      })
    }
    .width('100%').padding({ left: 12, right: 12 })
  }

  @Builder
  colorTabContent() {
    Scroll() {
      Column() {

        // 卡片容器
        Column() {

          // ===== 预设颜色标题 =====
          Text('预设颜色')
            .fontSize(13)
            .fontColor($r('sys.color.ohos_id_color_text_secondary'))
            .width('100%')
            .padding({ bottom: 14 })

          // ===== Grid 颜色选择 =====
          Grid() {
            ForEach(PRESET_COLORS, (item: ThemeColorItem) => {

              GridItem() {
                Column({ space: 6 }) {

                  Stack({ alignContent: Alignment.Center }) {

                    Row()
                      .width(44)
                      .height(44)
                      .borderRadius(22)
                      .backgroundColor(item.hex)

                    if (this.state.accentColor === item.hex) {
                      SymbolGlyph($r('sys.symbol.checkmark'))
                        .fontSize(18)
                        .fontColor(['#FFFFFF'])
                        .fontWeight(FontWeight.Bold)
                        .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                    }
                  }
                  .width(44)
                  .height(44)
                  .border({
                    width: this.state.accentColor === item.hex ? 2.5 : 0,
                    color: item.hex,
                    radius: 24
                  })
                  .padding(this.state.accentColor === item.hex ? 2 : 0)

                  Text(item.label)
                    .fontSize(11)
                    .fontColor(
                      this.state.accentColor === item.hex
                        ? item.hex
                        : $r('sys.color.ohos_id_color_text_tertiary')
                    )
                }
                .alignItems(HorizontalAlign.Start)
                .onClick(() => {
                  this.state.accentColor = item.hex
                  this.customHex = ''
                  this.customHexError = ''
                  BrowserStorage.saveTheme(this.state)
                })
              }

            }, (item: ThemeColorItem) => item.hex)
          }
          .columnsTemplate('1fr 1fr 1fr 1fr')
          .columnsGap(12)
          .rowsGap(18)

          // ===== 自定义颜色 =====
          Text('自定义颜色')
            .fontSize(13)
            .fontColor($r('sys.color.ohos_id_color_text_secondary'))
            .width('100%')
            .padding({ top: 24, bottom: 10 })

          Row({ space: 12 }) {

            Row()
              .width(36)
              .height(36)
              .borderRadius(18)
              .backgroundColor(
                /^[0-9A-Fa-f]{6}$/.test(this.customHex.replace(/^#+/, ''))
                  ? '#' + this.customHex.replace(/^#+/, '').toUpperCase()
                  : '#E0E0E0'
              )
              .border({
                width: 1,
                color: $r('sys.color.ohos_id_color_list_separator'),
                radius: 18
              })

            TextInput({
              text: this.customHex,
              placeholder: '输入 6 位十六进制，如 FF5733'
            })
              .layoutWeight(1)
              .height(44)
              .fontSize(14)
              .fontColor($r('sys.color.ohos_id_color_text_primary'))
              .placeholderColor($r('sys.color.ohos_id_color_text_tertiary'))
              .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
              .borderRadius(12)
              .padding({ left: 14, right: 14 })
              .caretColor(this.state.accentColor)
              .onChange((v: string) => {
                this.visualEffect(new hdsEffect.HdsEffectBuilder()
                  .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
                  .buildEffect())
                this.customHex = v
                this.customHexError = ''
              })
              .onSubmit(() => {
                this.applyCustomColor()
              })

            Button({ type: ButtonType.Normal }) {
              Text('应用')
                .fontSize(14)
                .fontColor('#FFFFFF')
            }
            .height(44)
            .padding({ left: 18, right: 18 })
            .borderRadius(12)
            .backgroundColor(this.state.accentColor)
            .onClick(() => {
              this.applyCustomColor()
            })
          }

          if (this.customHexError.length > 0) {
            Text(this.customHexError)
              .fontSize(12)
              .fontColor('#EF4444')
              .width('100%')
              .padding({ top: 6 })
          }

        }
        .width('100%')
        .padding(20)
        .backgroundColor($r('sys.color.ohos_id_color_background'))
        .borderRadius(16)
        .margin({ left: 16, right: 16, top: 16 })

        Row().height(40)
      }
    }
    .scrollBar(BarState.Off)
    .layoutWeight(1)
    .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
  }


  // ---- 背景图 tab ----
  @Builder
  bgImageTabContent() {
    Column({ space: 0 }) {

      // 当前背景预览（Swiper 轮播：当前图 + 历史记录）
      Column() {
        if (this.state.homeBgImageUri.length > 0 || this.state.bgImageHistory.length > 0) {
          // 有图：Swiper 轮播
          Swiper() {
            // 第一张：当前图（有当前图时展示）
            if (this.state.homeBgImageUri.length > 0) {
              Stack({ alignContent: Alignment.BottomEnd }) {
                Image(this.state.homeBgImageUri)
                  .width('100%')
                  .aspectRatio(this.isWideDevice ? 16 / 10 : 9 / 16)
                  .constraintSize({ maxHeight: this.isWideDevice ? 260 : 340 })
                  .objectFit(ImageFit.Cover)
                  .borderRadius(16)
                // 当前图右下角标记
                Text('当前')
                  .fontSize(11).fontColor('#FFFFFF').fontWeight(FontWeight.Medium)
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .backgroundColor('#66000000')
                  .borderRadius(8)
                  .margin({ right: 10, bottom: 10 })
              }
            }
            // 历史图：点击可切换为当前背景
            ForEach(this.state.bgImageHistory, (uri: string) => {
              Stack({ alignContent: Alignment.BottomEnd }) {
                Image(uri)
                  .width('100%')
                  .aspectRatio(this.isWideDevice ? 16 / 10 : 9 / 16)
                  .constraintSize({ maxHeight: this.isWideDevice ? 260 : 340 })
                  .objectFit(ImageFit.Cover)
                  .borderRadius(16)
                  .onClick(() => {
                    // 把当前图推入历史，把点击的历史图设为当前
                    const prev = this.state.homeBgImageUri;
                    let history = this.state.bgImageHistory.filter(u => u !== uri);
                    if (prev && prev !== uri) {
                      history = [prev, ...history].slice(0, 5);
                    }
                    this.state.bgImageHistory = history;
                    this.state.homeBgImageUri = uri;
                    BrowserStorage.saveTheme(this.state);
                  })
                // 右下角删除按钮
                Button({ type: ButtonType.Circle, stateEffect: true }) {
                  SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
                    .fontSize(20).fontColor(['#FFFFFF']).renderingStrategy(SymbolRenderingStrategy.SINGLE)
                }
                .width(32).height(32)
                .backgroundColor('#66000000')
                .margin({ right: 10, bottom: 10 })
                .onClick(() => {
                  this.state.bgImageHistory = this.state.bgImageHistory.filter(u => u !== uri);
                  BrowserStorage.saveTheme(this.state);
                })
                .visualEffect(new hdsEffect.HdsEffectBuilder()
                  .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
                  .buildEffect())
              }
            }, (uri: string) => uri)
          }
          .vertical(false)
          .autoPlay(false)
          .displayArrow(false)
          .effectMode(EdgeEffect.None)
          .indicator(new DotIndicator()
            .itemWidth(6).itemHeight(6)
            .selectedItemWidth(12).selectedItemHeight(6)
            .color($r('sys.color.comp_background_secondary'))
            .selectedColor($r('sys.color.comp_background_emphasize')))
          .margin({ bottom: 16 })
        } else {
          // 无图：占位区
          Column({ space: 10 }) {
            SymbolGlyph($r('sys.symbol.ai_edit'))
              .fontSize(40).fontColor([$r('sys.color.ohos_id_color_text_tertiary')])
              .renderingStrategy(SymbolRenderingStrategy.SINGLE)
            Text('尚未设置背景图片')
              .fontSize(14).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
          }
          .width('100%')
          .aspectRatio(this.isWideDevice ? 16 / 10 : 9 / 16)
          .constraintSize({ maxHeight: this.isWideDevice ? 260 : 340 })
          .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
          .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
          .borderRadius(16).margin({ bottom: 16 })
        }
      }
      .width('100%').padding({ left: 20, right: 20, top: 20 })

      // 操作按钮
      Column({ space: 10 }) {
        // 选择图片
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 10 }) {
            SymbolGlyph($r('sys.symbol.file_preview'))
              .fontSize(18).fontColor(['#FFFFFF']).renderingStrategy(SymbolRenderingStrategy.SINGLE)
            Text(this.state.homeBgImageUri.length > 0 ? '重新选择图片' : '从相册选择图片')
              .fontSize(16).fontColor('#FFFFFF').fontWeight(FontWeight.Medium)
          }
        }
        .width('88%').height(52).borderRadius(26)
        .backgroundColor(this.state.accentColor)
        .onClick(() => { this.pickImage(); })
        .visualEffect(new hdsEffect.HdsEffectBuilder()
          .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
          .buildEffect())

        // 清除（仅在有图时显示）
        if (this.state.homeBgImageUri.length > 0) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.trash'))
                .fontSize(18).fontColor(['#EF4444']).renderingStrategy(SymbolRenderingStrategy.SINGLE)
              Text('清除背景图片')
                .fontSize(16).fontColor('#EF4444').fontWeight(FontWeight.Medium)
            }
          }
          .width('88%').height(52).borderRadius(26)
          .backgroundColor($r('sys.color.ohos_id_color_background'))
          .onClick(() => {
            const prev = this.state.homeBgImageUri;
            if (prev) {
              let history = this.state.bgImageHistory.filter(u => u !== prev);
              history = [prev, ...history].slice(0, 5);
              this.state.bgImageHistory = history;
            }
            this.state.homeBgImageUri = '';
            BrowserStorage.saveTheme(this.state);
          })
          .visualEffect(new hdsEffect.HdsEffectBuilder()
            .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
            .buildEffect())
        }
      }
      .width('100%').alignItems(HorizontalAlign.Center)

      Row().layoutWeight(1)
    }
    .width('100%').layoutWeight(1)
    .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
  }

  // ---- sheet 主体 ----
  @Builder
  sheetContent() {
    Column() {

      // 顶部预览条（主题色）
      Row({ space: 14 }) {
        Row().width(48).height(48).borderRadius(14).backgroundColor(this.state.accentColor)
        Column({ space: 3 }) {
          Text('当前主题色').fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
          Text(this.state.accentColor.toString())
            .fontSize(18).fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.ohos_id_color_text_primary')).letterSpacing(1)
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1)
        // 效果预览
        Column({ space: 6 }) {
          Button({ type: ButtonType.Normal }) {
            Text('按钮').fontSize(12).fontColor('#FFFFFF')
          }
          .height(28).padding({ left: 14, right: 14 }).borderRadius(14)
          .backgroundColor(this.state.accentColor)
          Row({ space: 5 }) {
            Row().width(14).height(14).borderRadius(7).backgroundColor(this.state.accentColor)
            Text('选项').fontSize(12).fontColor(this.state.accentColor)
          }
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%').padding({ left: 20, right: 20, top: 8, bottom: 16 })
      .backgroundColor($r('sys.color.ohos_id_color_background'))

      Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

      // Tab 切换栏
      Row() {
        Column() {
          Text('主题色').fontSize(15)
            .fontColor(this.activeTab === 0 ? this.state.accentColor : $r('sys.color.ohos_id_color_text_secondary'))
            .fontWeight(this.activeTab === 0 ? FontWeight.Medium : FontWeight.Normal)
          Row().width(this.activeTab === 0 ? 24 : 0).height(2).borderRadius(1)
            .backgroundColor(this.state.accentColor).margin({ top: 4 })
            .animation({ duration: 200, curve: Curve.EaseOut })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center).padding({ top: 10, bottom: 10 })
        .onClick(() => { this.activeTab = 0; })
        .visualEffect(new hdsEffect.HdsEffectBuilder()
          .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
          .buildEffect())

        Column() {
          Text('背景图片').fontSize(15)
            .fontColor(this.activeTab === 1 ? this.state.accentColor : $r('sys.color.ohos_id_color_text_secondary'))
            .fontWeight(this.activeTab === 1 ? FontWeight.Medium : FontWeight.Normal)
          Row().width(this.activeTab === 1 ? 32 : 0).height(2).borderRadius(1)
            .backgroundColor(this.state.accentColor).margin({ top: 4 })
            .animation({ duration: 200, curve: Curve.EaseOut })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center).padding({ top: 10, bottom: 10 })
        .onClick(() => { this.activeTab = 1; })
        .visualEffect(new hdsEffect.HdsEffectBuilder()
          .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
          .buildEffect())
      }
      .width('100%').backgroundColor($r('sys.color.ohos_id_color_background'))

      Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

      // Tab 内容
      if (this.activeTab === 0) {
        this.colorTabContent()
      } else {
        this.bgImageTabContent()
      }
    }
    .width('100%').height('100%')
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [ SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '主题与背景' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// UA 数据
// =====================================================

export class UaItem {
  id: string = '';
  label: string = '';
  desc: string = '';
  ua: string = '';
}

export const UA_PRESETS: UaItem[] = (() => {
  const list: UaItem[] = [];
  const add = (id: string, label: string, desc: string, ua: string) => {
    const item = new UaItem();
    item.id = id; item.label = label; item.desc = desc; item.ua = ua;
    list.push(item);
  };
  add('default',        '默认',           '跟随系统 WebView',    '');
  add('android_chrome', 'Android Chrome', '模拟 Android 移动端',
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36');
  add('iphone',         'iPhone Safari',  '模拟 iOS 移动端',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1');
  add('ipad',           'iPad Safari',    '模拟 iPad 平板端',
    'Mozilla/5.0 (iPad; CPU OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1');
  add('windows_chrome', 'Windows Chrome', '模拟 PC 桌面端',
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36');
  add('mac_safari',     'macOS Safari',   '模拟 Mac 桌面端',
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_4) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15');
  add('googlebot',      '搜索引擎爬虫',   '模拟 Googlebot',
    'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)');
  return list;
})();

// =====================================================
// UA Sheet
// =====================================================
@Component
export struct UaSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  // 是否有可用的 WebView（BrowserPage 上下文中为 true，设置页为 false）
  hasWebview: boolean = false;

  onTrigger() { this.isShow = true; }
  close() { this.isShow = false; }

  get currentId(): string {
    const found = UA_PRESETS.find(p => p.ua === this.state.userAgent);
    return found ? found.id : 'default';
  }

  applyUa(ua: string) {
    this.state.userAgent = ua;
    // 只在 BrowserPage 上下文（有真实 WebView）时才调 setCustomUserAgent
    if (this.hasWebview) {
      try {
        this.state.controller.setCustomUserAgent(ua);
        if (this.state.currentUrl && this.state.currentUrl !== 'about:blank') {
          this.state.controller.refresh();
        }
      } catch (_) {}
    }
    BrowserStorage.saveUserAgent(this.state);
  }

  @Builder
  sheetContent() {
    Column() {

      // 当前 UA 展示
      Column({ space: 4 }) {
        Text('当前 User-Agent')
          .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary')).width('100%')
        Text(this.state.userAgent.length > 0 ? this.state.userAgent : '跟随系统默认')
          .fontSize(13).fontColor($r('sys.color.ohos_id_color_text_secondary'))
          .width('100%').maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%').padding({ left: 20, right: 20, top: 4, bottom: 16 })
      .backgroundColor($r('sys.color.ohos_id_color_background'))

      // 设置页提示（无 WebView 时）
      if (!this.hasWebview) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.info_circle'))
            .fontSize(14).fontColor([$r('sys.color.ohos_id_color_text_tertiary')])
            .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          Text('在浏览器中打开网页后生效')
            .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
        }
        .width('100%').padding({ left: 20, right: 20, bottom: 8 })
        .backgroundColor($r('sys.color.ohos_id_color_background'))
      }

      Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

      // 预设列表
      Scroll() {
        Column() {
          Text('选择模式')
            .fontSize(13).fontColor($r('sys.color.ohos_id_color_text_secondary'))
            .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 10 })

          Column() {
            ForEach(UA_PRESETS, (item: UaItem, idx: number) => {
              Row() {
                Button({ type: ButtonType.Circle, stateEffect: false }) {
                  SymbolGlyph(
                    item.id === 'default'        ? $r('sys.symbol.gearshape')           :
                      item.id === 'android_chrome' ? $r('sys.symbol.device_2') :
                        item.id === 'iphone'         ? $r('sys.symbol.device_band')                            :
                          item.id === 'ipad'           ? $r('sys.symbol.unknown_device')                    :
                            item.id === 'windows_chrome' ? $r('sys.symbol.display')                           :
                              item.id === 'mac_safari'     ? $r('sys.symbol.peripheral_device')      :
                                $r('sys.symbol.Huawei_logo')
                  )
                    .fontSize(18)
                    .fontColor([this.currentId === item.id
                      ? this.state.accentColor : $r('sys.color.ohos_id_color_text_secondary')])
                    .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                }
                .width(40).height(40).margin({ right: 14 })
                .backgroundColor(this.currentId === item.id ? this.state.iconBgColor : $r('sys.color.comp_background_tertiary'))

                Column({ space: 3 }) {
                  Text(item.label)
                    .fontSize(16).fontColor($r('sys.color.ohos_id_color_text_primary'))
                    .fontWeight(this.currentId === item.id ? FontWeight.Medium : FontWeight.Normal)
                  Text(item.desc)
                    .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                }
                .alignItems(HorizontalAlign.Start).layoutWeight(1)

                if (this.currentId === item.id) {
                  SymbolGlyph($r('sys.symbol.checkmark'))
                    .fontSize(16).fontColor([this.state.accentColor])
                    .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                }
              }
              .width('100%').height(64).padding({ left: 16, right: 16 })
              .onClick(() => { this.applyUa(item.ua); this.close(); })
              .visualEffect(new hdsEffect.HdsEffectBuilder()
                .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
                .buildEffect())

              if (idx < UA_PRESETS.length - 1) {
                Divider().strokeWidth(0.5)
                  .color($r('sys.color.ohos_id_color_list_separator'))
                  .margin({ left: 70 })
              }
            })
          }
          .backgroundColor($r('sys.color.ohos_id_color_background'))
          .borderRadius(16).margin({ left: 16, right: 16 }).clip(true)

          Row().height(40)
        }
      }
      .scrollBar(BarState.Off).layoutWeight(1)
      .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
    }
    .width('100%').height('100%')
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: 'User-Agent' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 下载管理 Sheet
// =====================================================
@Component
export struct DownloadSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;

  onTrigger() { this.isShow = true; }
  close() { this.isShow = false; }

  formatSize(bytes: number): string {
    if (bytes <= 0) return '未知';
    if (bytes < 1024) return bytes + ' B';
    if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB';
    return (bytes / 1024 / 1024).toFixed(1) + ' MB';
  }

  formatSpeed(bps: number): string {
    if (bps <= 0) return '';
    if (bps < 1024) return bps + ' B/s';
    if (bps < 1024 * 1024) return (bps / 1024).toFixed(0) + ' KB/s';
    return (bps / 1024 / 1024).toFixed(1) + ' MB/s';
  }

  statusIcon(status: string): Resource {
    if (status === DownloadStatus.FINISHED) return $r('sys.symbol.checkmark_circle_fill');
    if (status === DownloadStatus.FAILED)   return $r('sys.symbol.xmark_circle_fill');
    return $r('sys.symbol.arrow_down_circle');
  }

  statusColor(status: string): string {
    if (status === DownloadStatus.FINISHED) return '#22C55E';
    if (status === DownloadStatus.FAILED)   return '#EF4444';
    return this.state.accentColor.toString();
  }

  @Builder
  sheetContent() {
    Column() {

      // 顶部统计栏
      Row({ space: 0 }) {
        Column({ space: 2 }) {
          Text(this.state.downloads.filter(d => d.status === DownloadStatus.DOWNLOADING).length.toString())
            .fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.state.accentColor)
          Text('下载中').fontSize(11).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center)

        Divider().vertical(true).height(32).strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

        Column({ space: 2 }) {
          Text(this.state.downloads.filter(d => d.status === DownloadStatus.FINISHED).length.toString())
            .fontSize(22).fontWeight(FontWeight.Bold).fontColor('#22C55E')
          Text('已完成').fontSize(11).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center)

        Divider().vertical(true).height(32).strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

        Column({ space: 2 }) {
          Text(this.state.downloads.filter(d => d.status === DownloadStatus.FAILED).length.toString())
            .fontSize(22).fontWeight(FontWeight.Bold).fontColor('#EF4444')
          Text('失败').fontSize(11).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Center)
      }
      .width('100%').height(64)
      .backgroundColor($r('sys.color.ohos_id_color_background'))

      Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

      // 列表
      if (this.state.downloads.length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.arrow_down_circle'))
            .fontSize(52).fontColor([$r('sys.color.ohos_id_color_text_tertiary')])
            .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          Text('暂无下载记录').fontSize(15).fontColor($r('sys.color.ohos_id_color_text_secondary'))
        }
        .width('100%').layoutWeight(1)
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
        .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
      } else {
        // 清除已完成按钮
        if (this.state.downloads.some(d => d.status !== DownloadStatus.DOWNLOADING)) {
          Row() {
            Blank()
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.trash'))
                  .fontSize(14).fontColor([$r('sys.color.ohos_id_color_text_secondary')])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                Text('清除已完成').fontSize(14).fontColor($r('sys.color.ohos_id_color_text_secondary'))
              }
            }
            .backgroundColor(Color.Transparent).height(36).padding({ left: 12, right: 16 })
            .onClick(() => {
              this.state.downloads = this.state.downloads.filter(d => d.status === DownloadStatus.DOWNLOADING);
            })
          }
          .width('100%').height(44)
          .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
          .padding({ right: 4 })
        }

        List({ space: 0 }) {
          ForEach(this.state.downloads, (item: DownloadItem) => {
            ListItem() {
              Column({ space: 0 }) {
                Row() {
                  // 状态图标
                  Stack({ alignContent: Alignment.Center }) {
                    if (item.status === DownloadStatus.DOWNLOADING) {
                      Progress({ value: item.percent, total: 100, type: ProgressType.Ring })
                        .width(44).height(44)
                        .color(this.state.accentColor)
                        .backgroundColor(this.state.trackBgColor)
                        .style({ strokeWidth: 3 })
                      Text(item.percent + '%')
                        .fontSize(10).fontColor(this.state.accentColor).fontWeight(FontWeight.Medium)
                    } else {
                      Button({ type: ButtonType.Circle, stateEffect: false }) {
                        SymbolGlyph(this.statusIcon(item.status))
                          .fontSize(22).fontColor([this.statusColor(item.status)])
                          .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                      }
                      .width(44).height(44).backgroundColor($r('sys.color.comp_background_tertiary'))
                    }
                  }
                  .width(44).height(44).margin({ right: 14 })

                  // 文件信息
                  Column({ space: 4 }) {
                    Text(item.fileName)
                      .fontSize(15).fontColor($r('sys.color.ohos_id_color_text_primary'))
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .fontWeight(FontWeight.Medium)

                    if (item.status === DownloadStatus.DOWNLOADING) {
                      Row({ space: 8 }) {
                        Text(this.formatSize(item.receivedBytes) + ' / ' + this.formatSize(item.totalBytes))
                          .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                        if (item.speed > 0) {
                          Text(this.formatSpeed(item.speed))
                            .fontSize(12).fontColor(this.state.accentColor)
                        }
                      }
                    } else if (item.status === DownloadStatus.FINISHED) {
                      Text(this.formatSize(item.totalBytes) + '  ' + item.time)
                        .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                    } else if (item.status === DownloadStatus.FAILED) {
                      Text('下载失败  错误码: ' + item.errorCode)
                        .fontSize(12).fontColor('#EF4444')
                    }
                  }
                  .alignItems(HorizontalAlign.Start).layoutWeight(1)
                }
                .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })

                // 进度条（下载中时显示）
                if (item.status === DownloadStatus.DOWNLOADING) {
                  Progress({ value: item.percent, total: 100, type: ProgressType.Linear })
                    .width('100%').height(2)
                    .color(this.state.accentColor).backgroundColor(this.state.trackBgColor)
                    .margin({ left: 74 }).width('calc(100% - 90vp)')
                }
              }
              .width('100%')
              .backgroundColor($r('sys.color.ohos_id_color_background'))
            }
          })
        }
        .divider({ strokeWidth: 0.5, color: $r('sys.color.ohos_id_color_list_separator'), startMargin: 74 })
        .scrollBar(BarState.Off).layoutWeight(1)
        .nestedScroll({ scrollForward: NestedScrollMode.PARENT_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
        .backgroundColor($r('sys.color.ohos_id_color_background'))
      }
    }
    .width('100%').height('100%')
    .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '下载管理' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 搜索引擎 Sheet
// =====================================================

interface SearchEngineItem {
  id: string;
  name: string;
  icon: Resource;
  url: string;   // 含 {q} 占位符
}

const SEARCH_ENGINES: SearchEngineItem[] = [
  { id: 'baidu',  name: '百度',   icon: $r('sys.symbol.magnifyingglass'),            url: 'https://www.baidu.com/s?wd={q}' },
  { id: 'quark',  name: '夸克',   icon: $r('sys.symbol.magnifyingglass'),    url: 'https://quark.sm.cn/s?q={q}' },
  { id: 'google', name: 'Google', icon: $r('sys.symbol.magnifyingglass_house'),                      url: 'https://www.google.com/search?q={q}' },
  { id: 'sogou',  name: '搜狗',   icon: $r('sys.symbol.magnifyingglass_circle'),     url: 'https://www.sogou.com/web?query={q}' },
  { id: 'yandex', name: 'Yandex', icon: $r('sys.symbol.magnifyingglass_tv'),   url: 'https://yandex.com/search/?text={q}' },
];

@Component
export struct SearchSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  @State customUrl: string = '';
  @State customUrlError: string = '';
  hasWebview: boolean = false;
  onEngineChanged: (keyword: string) => void = () => {};

  onTrigger() { this.isShow = true; }
  close() { this.isShow = false; }

  aboutToAppear() {
    this.customUrl = this.state.customSearchUrl;
  }

  // 从当前 URL 里提取搜索关键词
  extractKeyword(): string {
    try {
      const currentUrl = this.state.currentUrl;
      if (!currentUrl || currentUrl === 'about:blank') return '';
      // 常见搜索参数：q, wd, query, text, word, p
      const paramNames = ['q', 'wd', 'query', 'text', 'word', 'p'];
      const u = url.URL.parseURL(currentUrl);
      for (const p of paramNames) {
        const v = u.params.get(p);
        if (v) return v;
      }
    } catch (_) {}
    return '';
  }

  selectEngine(id: string) {
    this.state.searchEngineId = id;
    BrowserStorage.saveSearchEngine(this.state);
    if (this.hasWebview) {
      const keyword = this.extractKeyword();
      this.onEngineChanged(keyword);
    }
  }

  applyCustomUrl() {
    const t = this.customUrl.trim();
    if (!t) { this.customUrlError = '请输入搜索 URL'; return; }
    if (!t.includes('{q}')) { this.customUrlError = 'URL 中必须包含 {q} 作为关键词占位符'; return; }
    this.state.customSearchUrl = t;
    this.state.searchEngineId = 'custom';
    this.customUrlError = '';
    BrowserStorage.saveSearchEngine(this.state);
    if (this.hasWebview) {
      const keyword = this.extractKeyword();
      this.onEngineChanged(keyword);
    }
  }

  @Builder
  sheetContent() {
    Column() {

      // 预设引擎列表
      Column() {
        ForEach(SEARCH_ENGINES, (item: SearchEngineItem, idx: number) => {
          Row() {
            Button({ type: ButtonType.Circle, stateEffect: false }) {
              SymbolGlyph(item.icon)
                .fontSize(18)
                .fontColor([this.state.searchEngineId === item.id
                  ? this.state.accentColor
                  : $r('sys.color.ohos_id_color_text_secondary')])
                .renderingStrategy(SymbolRenderingStrategy.SINGLE)
            }
            .width(36).height(36)
            .backgroundColor(this.state.searchEngineId === item.id
              ? this.state.accentColor.toString() + '26'
              : $r('sys.color.comp_background_tertiary'))
            .margin({ right: 14 })

            Text(item.name)
              .fontSize(16)
              .fontColor($r('sys.color.ohos_id_color_text_primary'))
              .fontWeight(this.state.searchEngineId === item.id ? FontWeight.Medium : FontWeight.Normal)
              .layoutWeight(1)

            if (this.state.searchEngineId === item.id) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(16).fontColor([this.state.accentColor])
                .renderingStrategy(SymbolRenderingStrategy.SINGLE)
            }
          }
          .width('100%').height(56).padding({ left: 16, right: 16 })
          .onClick(() => {
            this.selectEngine(item.id);
          })

          if (idx < SEARCH_ENGINES.length - 1) {
            Divider().strokeWidth(0.5)
              .color($r('sys.color.ohos_id_color_list_separator'))
              .margin({ left: 66 })
          }
        })
      }
      .backgroundColor($r('sys.color.ohos_id_color_background'))
      .borderRadius(16).margin({ left: 16, right: 16, top: 16, bottom: 12 })
      .clip(true)

      // 自定义搜索引擎
      Column({ space: 8 }) {
        Row() {
          Button({ type: ButtonType.Circle, stateEffect: false }) {
            SymbolGlyph($r('sys.symbol.search_things'))
              .fontSize(18)
              .fontColor([this.state.searchEngineId === 'custom'
                ? this.state.accentColor
                : $r('sys.color.ohos_id_color_text_secondary')])
              .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          }
          .width(36).height(36)
          .backgroundColor(this.state.searchEngineId === 'custom'
            ? this.state.accentColor.toString() + '26'
            : $r('sys.color.comp_background_tertiary'))
          .margin({ right: 14 })

          Text('自定义')
            .fontSize(16)
            .fontColor($r('sys.color.ohos_id_color_text_primary'))
            .fontWeight(this.state.searchEngineId === 'custom' ? FontWeight.Medium : FontWeight.Normal)
            .layoutWeight(1)

          if (this.state.searchEngineId === 'custom') {
            SymbolGlyph($r('sys.symbol.checkmark'))
              .fontSize(16).fontColor([this.state.accentColor])
              .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          }
        }
        .width('100%').height(56).padding({ left: 16, right: 16 })

        // URL 输入框
        Column({ space: 6 }) {
          Row({ space: 10 }) {
            TextInput({
              text: this.customUrl,
              placeholder: 'https://example.com/search?q={q}'
            })
              .layoutWeight(1).height(44).fontSize(14)
              .fontColor($r('sys.color.ohos_id_color_text_primary'))
              .placeholderColor($r('sys.color.ohos_id_color_text_tertiary'))
              .backgroundColor($r('sys.color.comp_background_tertiary'))
              .borderRadius(10).padding({ left: 12, right: 12 })
              .caretColor(this.state.accentColor)
              .onChange((v: string) => { this.customUrl = v; this.customUrlError = ''; })
              .onSubmit(() => { this.applyCustomUrl(); })

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text('应用').fontSize(14).fontColor('#FFFFFF')
            }
            .height(44).padding({ left: 16, right: 16 })
            .backgroundColor(this.state.accentColor).borderRadius(10)
            .onClick(() => { this.applyCustomUrl(); })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())
          }
          .padding({ left: 16, right: 16 })

          if (this.customUrlError.length > 0) {
            Text(this.customUrlError)
              .fontSize(12).fontColor('#EF4444')
              .padding({ left: 16 }).width('100%')
          } else {
            Text('在 URL 中使用 {q} 作为搜索关键词的占位符')
              .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
              .padding({ left: 16 }).width('100%')
          }
        }
        .padding({ bottom: 12 })
      }
      .backgroundColor($r('sys.color.ohos_id_color_background'))
      .borderRadius(16).margin({ left: 16, right: 16, bottom: 16 })
      .clip(true)

    }
    .width('100%')
    .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '搜索引擎' },
        onDisappear: () => { this.close(); }
      })
  }
}

// =====================================================
// 快捷访问管理 Sheet
// =====================================================

@Component
export struct ShortcutSheet {
  @State lightSourceType: hdsEffect.PointLightSourceType = hdsEffect.PointLightSourceType.NONE;
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  @State isEditing: boolean = false;
  @State addName: string = '';
  @State addUrl: string = '';
  @State addError: string = '';
  @State dragFromIndex: number = -1;
  @State dragToIndex: number = -1;
  @State showAddForm: boolean = false;

  onTrigger() { this.isShow = true; }
  close() { this.isShow = false; this.isEditing = false; this.showAddForm = false; }

  // 删除快捷项
  removeShortcut(id: number) {
    const idx = this.state.shortcuts.findIndex(s => s.id === id);
    if (idx >= 0) {
      this.state.shortcuts.splice(idx, 1);
      BrowserStorage.saveShortcuts(this.state);
    }
  }

  // 手动添加快捷项
  addShortcut() {
    const name = this.addName.trim();
    const url = this.addUrl.trim();
    if (!name) { this.addError = '请输入名称'; return; }
    if (!url || (!url.startsWith('http://') && !url.startsWith('https://'))) {
      this.addError = '请输入有效的网址（以 http:// 或 https:// 开头）'; return;
    }
    const item = new ShortcutItem();
    item.id = Date.now();
    item.name = name;
    item.url = url;
    this.state.shortcuts.push(item);
    BrowserStorage.saveShortcuts(this.state);
    this.addName = '';
    this.addUrl = '';
    this.addError = '';
    this.showAddForm = false;
  }

  // 移动快捷项（拖拽排序）
  moveShortcut(from: number, to: number) {
    if (from < 0 || to < 0 || from === to) return;
    const arr = this.state.shortcuts;
    if (from >= arr.length || to >= arr.length) return;
    const item = arr.splice(from, 1)[0];
    arr.splice(to, 0, item);
    BrowserStorage.saveShortcuts(this.state);
  }

  // 快捷项图标（根据 url 特殊值）
  shortcutIcon(url: string): Resource {
    if (url === 'BOOKMARK') return $r('sys.symbol.star');
    if (url === 'HISTORY') return $r('sys.symbol.clock');
    return $r('sys.symbol.globe_badge_heart');
  }

  @Builder
  sheetContent() {
    Column() {
      // 顶部：开关 + 编辑按钮
      Row() {
        Column({ space: 2 }) {
          Text('快捷访问').fontSize(17).fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.ohos_id_color_text_primary'))
          Text('在主页显示快捷访问区域').fontSize(12)
            .fontColor($r('sys.color.ohos_id_color_text_secondary'))
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.state.showShortcuts })
          .selectedColor(this.state.accentColor)
          .onChange((on: boolean) => {
            this.state.showShortcuts = on;
            BrowserStorage.saveShortcuts(this.state);
          })
      }
      .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 16 })
      .backgroundColor($r('sys.color.ohos_id_color_background'))
      .borderRadius(16).margin({ left: 16, right: 16, top: 16 })

      // 快捷项列表
      Column() {
        // 列表标题行
        Row() {
          Text('快捷项').fontSize(13).fontColor($r('sys.color.ohos_id_color_text_secondary'))
            .layoutWeight(1)
          if (this.state.shortcuts.length > 0) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text(this.isEditing ? '完成' : '编辑')
                .fontSize(14).fontColor(this.state.accentColor)
            }
            .backgroundColor(Color.Transparent).height(32).padding({ left: 8, right: 8 })
            .onClick(() => { this.isEditing = !this.isEditing; })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())
          }
        }
        .width('100%').padding({ left: 16, right: 12, bottom: 8 })

        // 快捷项列表
        List() {
          ForEach(this.state.shortcuts, (item: ShortcutItem, idx: number) => {
            ListItem() {
              Row() {
                // 拖拽把手（编辑模式）
                if (this.isEditing) {
                  SymbolGlyph($r('sys.symbol.line_3_horizontal'))
                    .fontSize(18).fontColor([$r('sys.color.ohos_id_color_text_tertiary')])
                    .margin({ right: 12 })
                }

                // 图标
                Column() {
                  SymbolGlyph(this.shortcutIcon(item.url))
                    .fontSize(18).fontColor([this.state.accentColor])
                    .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                }
                .width(36).height(36)
                .backgroundColor(this.state.accentColor.toString() + '1A')
                .borderRadius(10).justifyContent(FlexAlign.Center)
                .margin({ right: 14 })

                Column({ space: 2 }) {
                  Text(item.name).fontSize(15)
                    .fontColor($r('sys.color.ohos_id_color_text_primary'))
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  if (item.url !== 'BOOKMARK' && item.url !== 'HISTORY') {
                    Text(item.url).fontSize(12)
                      .fontColor($r('sys.color.ohos_id_color_text_tertiary'))
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .alignItems(HorizontalAlign.Start).layoutWeight(1)

                // 删除按钮（编辑模式）
                if (this.isEditing) {
                  Button({ type: ButtonType.Circle, stateEffect: true }) {
                    SymbolGlyph($r('sys.symbol.minus_circle_fill'))
                      .fontSize(20).fontColor(['#EF4444'])
                      .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                  }
                  .width(36).height(36).backgroundColor(Color.Transparent)
                  .onClick(() => { this.removeShortcut(item.id); })
                  .visualEffect(new hdsEffect.HdsEffectBuilder()
                    .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
                    .buildEffect())
                }
              }
              .width('100%').height(64).padding({ left: 16, right: 16 })
              .alignItems(VerticalAlign.Center)
            }
            .draggable(this.isEditing)
            .onDragStart(() => {
              this.dragFromIndex = idx;
              return undefined;
            })
            .onDrop((event: DragEvent) => {
              this.moveShortcut(this.dragFromIndex, idx);
              this.dragFromIndex = -1;
            })

            if (idx < this.state.shortcuts.length - 1) {
              ListItem() {
                Divider().strokeWidth(0.5)
                  .color($r('sys.color.ohos_id_color_list_separator'))
                  .margin({ left: 66 })
              }
            }
          }, (item: ShortcutItem) => item.id.toString())

          // 末尾加号
          ListItem() {
            Row({ space: 14 }) {
              Column() {
                SymbolGlyph($r('sys.symbol.plus'))
                  .fontSize(18).fontColor([this.state.accentColor])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
              }
              .width(36).height(36)
              .backgroundColor(this.state.accentColor.toString() + '1A')
              .borderRadius(10).justifyContent(FlexAlign.Center)

              Text('添加快捷方式').fontSize(15).fontColor(this.state.accentColor)
            }
            .width('100%').height(64).padding({ left: 16, right: 16 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => { this.showAddForm = !this.showAddForm; })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())
          }
        }
        .scrollBar(BarState.Off).divider(null)
        .width('100%')
      }
      .backgroundColor($r('sys.color.ohos_id_color_background'))
      .borderRadius(16).margin({ left: 16, right: 16, top: 12 })
      .clip(true)

      // 添加表单
      if (this.showAddForm) {
        Column({ space: 10 }) {
          Text('添加快捷方式').fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.ohos_id_color_text_primary'))
            .width('100%')

          // 快捷添加：书签 / 历史记录
          Row({ space: 10 }) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.star'))
                  .fontSize(16).fontColor([this.state.accentColor])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                Text('书签').fontSize(14).fontColor(this.state.accentColor)
              }
            }
            .layoutWeight(1).height(44)
            .backgroundColor(this.state.accentColor.toString() + '1A')
            .borderRadius(10)
            .enabled(!this.state.shortcuts.some(s => s.url === 'BOOKMARK'))
            .opacity(this.state.shortcuts.some(s => s.url === 'BOOKMARK') ? 0.4 : 1)
            .onClick(() => {
              const item = new ShortcutItem(Date.now(), '书签', 'BOOKMARK');
              this.state.shortcuts = [...this.state.shortcuts, item];
              BrowserStorage.saveShortcuts(this.state);
              this.showAddForm = false;
            })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.clock'))
                  .fontSize(16).fontColor([this.state.accentColor])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
                Text('历史记录').fontSize(14).fontColor(this.state.accentColor)
              }
            }
            .layoutWeight(1).height(44)
            .backgroundColor(this.state.accentColor.toString() + '1A')
            .borderRadius(10)
            .enabled(!this.state.shortcuts.some(s => s.url === 'HISTORY'))
            .opacity(this.state.shortcuts.some(s => s.url === 'HISTORY') ? 0.4 : 1)
            .onClick(() => {
              const item = new ShortcutItem(Date.now(), '历史记录', 'HISTORY');
              this.state.shortcuts = [...this.state.shortcuts, item];
              BrowserStorage.saveShortcuts(this.state);
              this.showAddForm = false;
            })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())
          }

          Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

          TextInput({ text: this.addName, placeholder: '名称' })
            .height(44).fontSize(14).borderRadius(10)
            .backgroundColor($r('sys.color.comp_background_tertiary'))
            .caretColor(this.state.accentColor)
            .onChange((v: string) => { this.addName = v; this.addError = ''; })

          TextInput({ text: this.addUrl, placeholder: 'https://example.com' })
            .height(44).fontSize(14).borderRadius(10)
            .backgroundColor($r('sys.color.comp_background_tertiary'))
            .caretColor(this.state.accentColor)
            .onChange((v: string) => { this.addUrl = v; this.addError = ''; })
            .onSubmit(() => { this.addShortcut(); })

          if (this.addError.length > 0) {
            Text(this.addError).fontSize(12).fontColor('#EF4444').width('100%')
          }

          Row({ space: 10 }) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text('取消').fontSize(15).fontColor($r('sys.color.ohos_id_color_text_secondary'))
            }
            .layoutWeight(1).height(44).backgroundColor($r('sys.color.comp_background_tertiary'))
            .borderRadius(10)
            .onClick(() => { this.showAddForm = false; this.addName = ''; this.addUrl = ''; this.addError = ''; })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())

            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Text('添加').fontSize(15).fontColor('#FFFFFF').fontWeight(FontWeight.Medium)
            }
            .layoutWeight(1).height(44).backgroundColor(this.state.accentColor)
            .borderRadius(10)
            .onClick(() => { this.addShortcut(); })
            .visualEffect(new hdsEffect.HdsEffectBuilder()
              .pointLight({ illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER })
              .buildEffect())
          }
        }
        .padding(16)
        .backgroundColor($r('sys.color.ohos_id_color_background'))
        .borderRadius(16).margin({ left: 16, right: 16, top: 12 })
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
          .combine(TransitionEffect.translate({ y: -10 })))
      }

      Row().height(32)
    }
    .width('100%')
    .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: '快捷访问' },
        onDisappear: () => { this.close(); }
      })
  }
}
// =====================================================
// Cookie Sheet
// =====================================================
@Component
export struct CookieSheet {
  @Consume('browserState') state: BrowserState;
  @Prop @Watch('onTrigger') trigger: boolean = false;
  @State isShow: boolean = false;
  @State currentCookie: string = '';
  @State fetchUrl: string = '';
  @State statusMsg: string = '';

  onTrigger() {
    this.isShow = true;
    // 打开时自动读取当前页面的 Cookie
    this.fetchUrl = this.state.currentUrl !== 'about:blank' ? this.state.currentUrl : '';
    this.fetchCurrentCookie();
  }
  close() { this.isShow = false; }

  fetchCurrentCookie() {
    if (!this.fetchUrl) { this.currentCookie = ''; return; }
    webview.WebCookieManager.fetchCookie(this.fetchUrl)
      .then((cookie: string) => {
        this.currentCookie = cookie || '（暂无 Cookie）';
      })
      .catch((_: Error) => { this.currentCookie = '（读取失败）'; });
  }

  clearCurrentCookie() {
    if (!this.fetchUrl) return;
    webview.WebCookieManager.clearAllCookiesSync();
    webview.WebCookieManager.saveCookieAsync()
      .then(() => {
        this.currentCookie = '（已清除）';
        this.statusMsg = '已清除所有 Cookie';
      });
  }

  clearAllCookies() {
    webview.WebCookieManager.clearAllCookiesSync();
    webview.WebCookieManager.saveCookieAsync()
      .then(() => {
        this.currentCookie = '（已清除）';
        this.statusMsg = '已清除所有网站的 Cookie';
      });
  }

  @Builder
  sheetContent() {
    Column() {

      // 当前页 Cookie 展示
      Column({ space: 8 }) {
        Row() {
          SymbolGlyph($r('sys.symbol.cookie_slash'))
            .fontSize(14).fontColor([$r('sys.color.ohos_id_color_text_tertiary')])
            .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          Text(this.fetchUrl || '未打开任何网页')
            .fontSize(13).fontColor($r('sys.color.ohos_id_color_text_secondary'))
            .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ left: 6 })
        }
        .width('100%')

        Text(this.currentCookie || '（暂无 Cookie）')
          .fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
          .width('100%').maxLines(4).textOverflow({ overflow: TextOverflow.Ellipsis })
          .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
          .borderRadius(10).padding(12)
      }
      .width('100%').padding({ left: 20, right: 20, top: 12, bottom: 16 })
      .backgroundColor($r('sys.color.ohos_id_color_background'))

      if (this.statusMsg.length > 0) {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.checkmark_circle'))
            .fontSize(14).fontColor([this.state.accentColor])
            .renderingStrategy(SymbolRenderingStrategy.SINGLE)
          Text(this.statusMsg)
            .fontSize(13).fontColor(this.state.accentColor)
        }
        .width('100%').padding({ left: 20, right: 20, bottom: 12 })
        .backgroundColor($r('sys.color.ohos_id_color_background'))
      }

      Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator'))

      Scroll() {
        Column() {
          Text('操作')
            .fontSize(13).fontColor($r('sys.color.ohos_id_color_text_secondary'))
            .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 10 })

          Column() {
            // 刷新当前 Cookie
            Row() {
              Button({ type: ButtonType.Circle, stateEffect: false }) {
                SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                  .fontSize(18).fontColor([this.state.accentColor])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
              }
              .width(40).height(40).backgroundColor('#EEF3FF').margin({ right: 14 })
              Column({ space: 3 }) {
                Text('刷新').fontSize(16).fontColor($r('sys.color.ohos_id_color_text_primary'))
                Text('重新读取当前页 Cookie').fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
              }
              .alignItems(HorizontalAlign.Start).layoutWeight(1)
            }
            .width('100%').height(64).padding({ left: 16, right: 16 })
            .onClick(() => { this.statusMsg = ''; this.fetchCurrentCookie(); })

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 70 })

            // 清除当前网站
            Row() {
              Button({ type: ButtonType.Circle, stateEffect: false }) {
                SymbolGlyph($r('sys.symbol.trash'))
                  .fontSize(18).fontColor(['#F97316'])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
              }
              .width(40).height(40).backgroundColor('#FFF3EA').margin({ right: 14 })
              Column({ space: 3 }) {
                Text('清除当前网站 Cookie').fontSize(16).fontColor($r('sys.color.ohos_id_color_text_primary'))
                Text('仅清除当前页面所在域名').fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
              }
              .alignItems(HorizontalAlign.Start).layoutWeight(1)
            }
            .width('100%').height(64).padding({ left: 16, right: 16 })
            .enabled(this.fetchUrl.length > 0)
            .opacity(this.fetchUrl.length > 0 ? 1 : 0.4)
            .onClick(() => { this.clearCurrentCookie(); })

            Divider().strokeWidth(0.5).color($r('sys.color.ohos_id_color_list_separator')).margin({ left: 70 })

            // 清除所有
            Row() {
              Button({ type: ButtonType.Circle, stateEffect: false }) {
                SymbolGlyph($r('sys.symbol.trash_fill'))
                  .fontSize(18).fontColor(['#EF4444'])
                  .renderingStrategy(SymbolRenderingStrategy.SINGLE)
              }
              .width(40).height(40).backgroundColor('#FEEAEA').margin({ right: 14 })
              Column({ space: 3 }) {
                Text('清除所有 Cookie').fontSize(16).fontColor('#EF4444')
                Text('清除全部网站的 Cookie').fontSize(12).fontColor($r('sys.color.ohos_id_color_text_tertiary'))
              }
              .alignItems(HorizontalAlign.Start).layoutWeight(1)
            }
            .width('100%').height(64).padding({ left: 16, right: 16 })
            .onClick(() => { this.clearAllCookies(); })
          }
          .backgroundColor($r('sys.color.ohos_id_color_background'))
          .borderRadius(16).margin({ left: 16, right: 16 }).clip(true)

          Row().height(40)
        }
      }
      .scrollBar(BarState.Off).layoutWeight(1)
      .backgroundColor($r('sys.color.ohos_id_color_sub_background'))
    }
    .width('100%').height('100%')
  }

  build() {
    Row().width(0).height(0)
      .bindSheet($$this.isShow, this.sheetContent(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        preferType: SheetType.BOTTOM, dragBar: true,
        blurStyle: BlurStyle.Regular, backgroundColor: Color.Transparent,
        title: { title: 'Cookie 管理' },
        onDisappear: () => { this.close(); }
      })
  }
}