import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:framework/framework.dart';
import 'package:framework/widgets/_ballistic_indicator_ultimate.dart';
import 'package:intl/intl.dart';

import '../../../widgets/message_session.dart';
import '../../../widgets/timer_util.dart';
import 'addressed_preview.dart';
import 'geogroup_preview.dart';

class MessagesPage extends StatefulWidget {
  final PageContext context;

  final GeoGroupPreview? geoGroupPreview;

  final AddressedPreview? addressedPreview;
  final ValueListenable<AddressedPreview?>? addressedPreviewSource;

  const MessagesPage({Key? key, required this.context, this.geoGroupPreview,
      this.addressedPreview, this.addressedPreviewSource}) : super(key: key);

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage>
    with AutomaticKeepAliveClientMixin {
  @override
  // TODO: implement wantKeepAlive
  bool get wantKeepAlive => true;
  ScrollController? _scrollController;//滚动控制在基类中会被失放，此类不用再释放

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    _scrollController = ScrollController();
    _addressed = _currentAddressed;
    widget.addressedPreviewSource?.addListener(_updateAddressed);
  }

  AddressedPreview? _addressed;
  AddressedPreviewOpening? _addressedOpening;

  AddressedPreview? get _currentAddressed {
    final source = widget.addressedPreviewSource;
    return source == null ? widget.addressedPreview : source.value;
  }

  void _replaceAddressed(AddressedPreview? next) {
    if (identical(_addressed, next)) return;
    _addressed = next;
    _addressedOpening?.retire();
    _addressedOpening = null;
  }

  void _updateAddressed() {
    final next = _currentAddressed;
    if (!identical(_addressed, next)) setState(() => _replaceAddressed(next));
  }

  @override
  void didUpdateWidget(covariant MessagesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.addressedPreviewSource, widget.addressedPreviewSource)) {
      oldWidget.addressedPreviewSource?.removeListener(_updateAddressed);
      widget.addressedPreviewSource?.addListener(_updateAddressed);
      _addressedOpening?.retire();
      _addressedOpening = null;
    }
    _replaceAddressed(_currentAddressed);
  }

  void _openAddressed(AddressedPreview preview) {
    if (!mounted || !identical(_addressed, preview)) return;
    _addressedOpening?.retire();
    final opening = AddressedPreviewOpening();
    _addressedOpening = opening;
    Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => opening.guard(
        AddressedPreviewPage(preview: preview, opening: opening),
      ),
    ));
  }

  @override
  void dispose() {
    widget.addressedPreviewSource?.removeListener(_updateAddressed);
    _addressedOpening?.retire();
    _scrollController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BallisticIndicatorCustomScrollView(
      scrollController: _scrollController,
      appBar: SliverAppBar(
        title: Text(
          '地微',
          style: TextStyle(
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        pinned: true,
        floating: false,
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(
              Icons.add_circle_outline_sharp,
              size: 24,
            ),
          ),
        ],
      ),
      headerSettings: HeaderSettings(
          reservePixels: 100,
          expandPixels: MediaQuery.of(context).size.height - 50,
          buildChild: (settings, notify, direction) {
            return _renderExpandPanel();
          }),
      footerSettings: FooterSettings(
          reservePixels: 50.00,
          // onLoad: ()async{
          //
          // },
          buildChild: (settings, notify, direction) {
            return DotFooterView(
              footerSettings: settings,
              scrollDirection: direction,
              footerNotifier: notify,
            );
          }),
      display: Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Column(
          children: [
            _rendSearcher(),
            SizedBox(
              height: 10,
            ),
            _rendTopMessageSessionPanel(),
            SizedBox(
              height: 10,
            ),
            _rendBodyMessageSessionPanel(),
          ],
        ),
      ),
      positioneds: const [],
    );
  }

  _rendSearcher() {
    return Container(
      margin: EdgeInsets.only(
        left: 10,
        right: 10,
      ),
      padding: EdgeInsets.only(
        top: 6,
        bottom: 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_sharp,
            size: 18,
            color: Colors.grey,
          ),
          SizedBox(
            width: 5,
          ),
          Text(
            '搜索',
            style: TextStyle(
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rendTopMessageSessionPanel() {
    return Container(
      margin: EdgeInsets.only(
        left: 10,
        right: 10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0xFFefefef),
            blurRadius: 2,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          _renderMessageSessionView(
            MessageSession(
              title: '地微运动',
              faceSrc: 'message@0xe63c',
              text:
                  '[107条]开心小店：店庆促销活动广告语 1、迎“新”三步曲 店庆“四”吉祥 2.四周庆,势不可当!! 挡不住的诱惑,你相信吗? 3.四年铸就辉煌、开创百年未来! 4.三年你我,给利回馈! 5.生意兴隆,',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-04-14 12:32:26')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '惠客多超市南京路店',
              faceSrc: 'lib/portals/geotalk/images/examples/shandong.jpeg',
              text: '[32条]推出新大礼，快来看看。',
              isMute: true,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-04-14 11:22:26')
                  .toLocal(),
            ),
          ),
        ],
      ),
    );
  }

  _rendBodyMessageSessionPanel() {
    final preview = _addressed;
    return Container(
      margin: EdgeInsets.only(
        left: 10,
        right: 10,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0xFFefefef),
            blurRadius: 2,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          if (widget.geoGroupPreview != null)
            ListTile(
              key: const ValueKey('geogroup-preview'),
              leading: const Icon(Icons.groups_outlined),
              title: const Text('地理群聊预览'),
              subtitle: const Text('附近动态与群内消息'),
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) =>
                      GeoGroupPreviewPage(preview: widget.geoGroupPreview!),
                ),
              ),
            ),
          _renderMessageSessionView(
            MessageSession(
              title: '福田火车站',
              faceSrc: 'lib/portals/geotalk/images/examples/futian.jpg',
              text:
                  '[246条]我坐在章丘车站宽大明亮的候车大厅，准备从这里乘车去高密祭祖，看着来来往往的乘客，坐在候车椅上等候的顾客，人均一部手机自己玩儿自己的，环顾四周都是电子设备，很是方便。',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-04-13 14:22:26')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '塘头山东老家',
              faceSrc: 'lib/portals/geotalk/images/examples/shandong.jpg',
              text: '[5条]现在人多需排队，可线上排号。',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-04-12 23:22:26')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 75,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '静心',
              faceSrc: 'lib/portals/geotalk/images/examples/jingxin2.jpeg',
              text: '[位置]南宁街溜湖公园附近。',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-04-12 14:22:26')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '互联网事业一部',
              faceSrc: 'lib/portals/geotalk/images/examples/hezuo.png',
              text: '[12条]王兴：你来的可是时候啊，又是路上堵车吗？或者是什么原因？',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 14:22:26')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '日美旅游群',
              faceSrc: 'lib/portals/geotalk/images/examples/group1.png',
              text: '[21k]周川鸿：多年后你的儿子开着宾利上大学，暑假练开飞机，你呢，驾牛车！',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 4:54:27')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '有机大叔（生态）菜志强',
              faceSrc: 'lib/portals/geotalk/images/examples/mevu.jpeg',
              text: '[语音消息]',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 4:54:27')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '地微支付',
              faceSrc: 'lib/system/images/avatar2.jpg',
              text: '已支付¥12.00',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 4:54:27')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '2023合作伙伴第二期产品方案最终讨论案',
              faceSrc: 'lib/portals/geotalk/images/examples/hezou2.png',
              text: '[11条]“风东部售贷事业部-张洪峰”撤回了一条消息',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 4:54:27')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '东方不败',
              faceSrc: 'lib/portals/geotalk/images/examples/dfbb.png',
              text: '比如，入口后逻辑系统的列表界面，然后进去各个逻辑系统后的首页界面。',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 4:54:27')
                  .toLocal(),
            ),
          ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          if (preview == null)
            _renderMessageSessionView(
              MessageSession(
                title: '@你我他',
                faceSrc: 'lib/system/images/avatar2.jpg',
                text: '刘相阳：当地时间21日，日本首相岸田文雄抵达乌克兰首都基辅，会见乌克兰总统泽连司机，并举行了',
                isMute: false,
                time: DateFormat('yyyy-MM-dd HH:mm:ss')
                    .parse('2023-01-08 4:54:27')
                    .toLocal(),
              ),
            )
          else
            AnimatedBuilder(
              animation: preview,
              builder: (context, _) => ListTile(
                key: const Key('addressed-preview-entry'),
                title: const Text('@你我他'),
                subtitle: const Text('离线消息样例'),
                leading: const Icon(Icons.alternate_email),
                trailing: preview.hasUnread
                    ? const Icon(
                        Icons.circle,
                        key: Key('addressed-unread-indicator'),
                        size: 10,
                        color: Colors.red,
                        semanticLabel: '有新消息',
                      )
                    : null,
                onTap: () => _openAddressed(preview),
              ),
            ),
          SizedBox(
            child: Divider(
              height: 1,
              indent: 65,
            ),
          ),
          _renderMessageSessionView(
            MessageSession(
              title: '服务通知',
              faceSrc: 'message@0xe8aa',
              text: '[WPS]上线新功能，申请试用有奖励！',
              isMute: false,
              time: DateFormat('yyyy-MM-dd HH:mm:ss')
                  .parse('2023-01-08 4:54:27')
                  .toLocal(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderMessageSessionView(MessageSession messageSession) {
    var src = messageSession.faceSrc;
    dynamic face;
    if (src.startsWith('message@0x')) {
      src = src.substring('message@'.length);
      int color = int.parse(src);
      face = Icon(
        IconData(color, fontFamily: 'message'),
        size: 40,
        color: Colors.green,
      );
    } else {
      face = Image.asset(
        messageSession.faceSrc,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
      );
    }
    return Container(
      padding: EdgeInsets.only(
        left: 10,
        right: 10,
        bottom: 10,
        top: 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: face,
          ),
          SizedBox(
            width: 15,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        messageSession.title,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 16,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(
                      width: 4,
                    ),
                    Text(
                      timeUtils(
                          startTime: DateFormat('yyyy-MM-dd HH:mm:ss')
                              .format(messageSession.time)),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 2,
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        messageSession.text,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[400],
                        ),
                        overflow: TextOverflow.ellipsis,
                        strutStyle: StrutStyle(
                          height: 1.20,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 4,
                    ),
                    messageSession.isMute
                        ? Icon(
                            Icons.volume_mute_outlined,
                            size: 16,
                            color: Colors.grey[400],
                          )
                        : SizedBox.shrink(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderExpandPanel() {
    return Column(
      children: [
        Expanded(
          child: _renderExpandContent(),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (details) {
            _scrollController?.animateTo(
              _scrollController?.position.minScrollExtent ?? 0,
              duration: const Duration(
                milliseconds: 300,
              ),
              curve: Curves.linear,
            );
          },
          child: Container(
            constraints: const BoxConstraints.tightFor(width: double.infinity),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(
                bottom: BorderSide(
                  color: Colors.blueGrey,
                  width: 4,
                ),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.only(
                top: 10,
                bottom: 10,
              ),
              child: FaIcon(
                FontAwesomeIcons.circleArrowUp,
                color: Color(0xFFcecece),
                size: 16,
              ),
            ),
          ),
        )
      ],
    );
  }

  _renderExpandContent() {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      alignment: Alignment.center,
      child: BallisticSingleChildScrollView(
        display: Column(
          children: [
            Container(
              padding: EdgeInsets.only(
                top: 34,
              ),
              height: 80,
              alignment: Alignment.center,
              child: Text(
                '便夹',
                style: TextStyle(
                  fontSize: 16,
                ),
              ),
            ),
            SizedBox(height: 20,),
            Padding(
              padding: EdgeInsets.only(
                left: 30,
                right: 30,
              ),
              child: Column(
                children: [
                  Container(
                    child: Text(
                      '便捷服务',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    alignment: Alignment.centerLeft,
                  ),
                  SizedBox(
                    height: 20,
                  ),
                  Wrap(
                    spacing: 40,
                    runSpacing: 30,
                    alignment: WrapAlignment.start,
                    children: [
                      _rendItem(
                        title: '扫一扫',
                        iconData: IconData(
                          0xe8b5,
                          fontFamily: 'discoveries',
                        ),
                        color: Colors.brown,
                      ),
                      _rendItem(
                          iconData: IconData(
                            0xe647,
                            fontFamily: 'mines',
                          ),
                          color: Color(0xFFb36644),
                          title: '收付款'),
                      _rendItem(
                        title: '钱包',
                        iconData: IconData(
                          0xe649,
                          fontFamily: 'mines',
                        ),
                        color: Color(0xFF515151),
                      ),
                      _rendItem(
                        iconData: IconData(
                          0xe6c2,
                          fontFamily: 'mines',
                        ),
                        title: '券包',
                        color: Color(0xFF11b01e),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 40,
            ),
            Padding(
              padding: EdgeInsets.only(
                left: 30,
                right: 30,
              ),
              child: Column(
                children: [
                  Container(
                    child: Text(
                      '最近使用的小程序',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    alignment: Alignment.centerLeft,
                  ),
                  SizedBox(
                    height: 20,
                  ),
                  Wrap(
                    spacing: 40,
                    runSpacing: 30,
                    alignment: WrapAlignment.start,
                    children: [
                      _rendItem(
                        title: '扫一扫',
                        iconData: IconData(
                          0xe8b5,
                          fontFamily: 'discoveries',
                        ),
                        color: Colors.brown,
                      ),
                      _rendItem(
                          iconData: IconData(
                            0xe647,
                            fontFamily: 'mines',
                          ),
                          color: Color(0xFFb36644),
                          title: '收付款'),
                      _rendItem(
                        title: '钱包',
                        iconData: IconData(
                          0xe649,
                          fontFamily: 'mines',
                        ),
                        color: Color(0xFF515151),
                      ),
                      _rendItem(
                        iconData: IconData(
                          0xe6c2,
                          fontFamily: 'mines',
                        ),
                        title: '券包',
                        color: Color(0xFF11b01e),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 40,
            ),
            Padding(
              padding: EdgeInsets.only(
                left: 30,
                right: 30,
              ),
              child: Column(
                children: [
                  Container(
                    child: Text(
                      '我的小程序',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    alignment: Alignment.centerLeft,
                  ),
                  SizedBox(
                    height: 20,
                  ),
                  Wrap(
                    spacing: 40,
                    runSpacing: 30,
                    alignment: WrapAlignment.start,
                    children: [
                      _rendItem(
                        title: '扫一扫',
                        iconData: IconData(
                          0xe8b5,
                          fontFamily: 'discoveries',
                        ),
                        color: Colors.brown,
                      ),
                      _rendItem(
                          iconData: IconData(
                            0xe647,
                            fontFamily: 'mines',
                          ),
                          color: Color(0xFFb36644),
                          title: '收付款'),
                      _rendItem(
                        title: '钱包',
                        iconData: IconData(
                          0xe649,
                          fontFamily: 'mines',
                        ),
                        color: Color(0xFF515151),
                      ),
                      _rendItem(
                        iconData: IconData(
                          0xe6c2,
                          fontFamily: 'mines',
                        ),
                        title: '券包',
                        color: Color(0xFF11b01e),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        positioneds: [
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                '你的浏览痕迹将在此显示',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  _rendItem(
      {required IconData iconData,
      required String title,
      required Color color}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          iconData,
          size: 40,
          color: color,
        ),
        const SizedBox(
          height: 5,
        ),
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
