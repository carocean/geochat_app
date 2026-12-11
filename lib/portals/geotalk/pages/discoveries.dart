import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:framework/framework.dart';

import 'ai_knows_preview.dart';
import 'broadcast_application_preview.dart';
import 'downtown_preview.dart';
import 'fixed_place_preview.dart';
import 'official_news_preview.dart';
import 'topic_fixture.dart';
import 'x_share_preview.dart';

class DiscoveriesPage extends StatefulWidget {
  final PageContext context;

  final DowntownPreview? downtownPreview;

  final AiKnowsPreview? aiKnowsPreview;
  final OfficialNewsPreview? officialNewsPreview;
  final TopicFixture? topicFixture;
  final XSharePreview? xSharePreview;
  final FixedPlacePreview? fixedPlacePreview;
  final ValueListenable<BroadcastApplicationConditions>? broadcastApplicationConditions;

  const DiscoveriesPage({
    Key? key, required this.context, this.downtownPreview, this.aiKnowsPreview,
    this.officialNewsPreview, this.topicFixture, this.fixedPlacePreview,
    this.broadcastApplicationConditions, this.xSharePreview,
  })
      : super(key: key);

  @override
  State<DiscoveriesPage> createState() => _DiscoveriesPageState();
}

class _DiscoveriesPageState extends State<DiscoveriesPage>
    with AutomaticKeepAliveClientMixin {
  @override
  // TODO: implement wantKeepAlive
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    final fixture = widget.topicFixture;
    final xShare = widget.xSharePreview;
    final fixedPlace = widget.fixedPlacePreview;
    final application = widget.broadcastApplicationConditions;
    return BallisticSingleChildScrollView(
      display: Padding(
        padding: EdgeInsets.only(left: 5,right: 5),
        child: Column(
          children: [
            SimpleCardView(
              items: [
                SimpleCardViewItem(
                  title: '扫一扫',
                  icon: const Icon(
                    IconData(
                      0xe8b5,
                      fontFamily: 'discoveries',
                    ),
                    size: 24,
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 15,
            ),
            SimpleCardView(
              items: [
                SimpleCardViewItem(
                  title: '街市',
                  onTap: widget.downtownPreview == null
                      ? null
                      : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => DowntownFeedPage(
                                  preview: widget.downtownPreview!),
                            ),
                          ),
                  icon: const Icon(
                    IconData(
                      0xe623,
                      fontFamily: 'discoveries',
                    ),
                    size: 24,
                    color: Colors.green,
                  ),
                ),
                SimpleCardViewItem(
                  title: '说说',
                  onTap: fixture == null ? null : () => fixture.openSources(context),
                  icon: const Icon(
                    IconData(
                      0xe648,
                      fontFamily: 'discoveries',
                    ),
                    color: Colors.blueAccent,
                    size: 24,
                  ),
                ),
                if (fixture != null && fixture.hasBroadcast)
                  SimpleCardViewItem(
                    title: '广播话题预览',
                    icon: const Icon(Icons.campaign_outlined),
                    onTap: () => fixture.openSources(
                        context, TopicFixtureSource.broadcast),
                  ),
                if (widget.aiKnowsPreview != null)
                  SimpleCardViewItem(
                    title: 'AI Knows',
                    icon: const Icon(Icons.lightbulb_outline),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            AiKnowsPreviewPage(preview: widget.aiKnowsPreview!),
                      ),
                    ),
                  ),
                SimpleCardViewItem(
                  title: '话题',
                  onTap: fixture == null ? null : () => fixture.openPicker(context),
                  icon: const Icon(
                    IconData(
                      0xe665,
                      fontFamily: 'discoveries',
                    ),
                    color: Colors.deepOrangeAccent,
                    size: 24,
                  ),
                ),
                if (widget.officialNewsPreview != null)
                  SimpleCardViewItem(
                    title: '官方新闻',
                    icon: const Icon(Icons.article_outlined),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => OfficialNewsFeedPage(
                            preview: widget.officialNewsPreview!),
                      ),
                    ),
                  ),
                if (xShare != null)
                  SimpleCardViewItem(
                    title: 'X 分享预览',
                    icon: const Icon(Icons.swap_horiz),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => XSharePreviewPage(preview: xShare),
                      ),
                    ),
                  ),
                if (fixedPlace != null)
                  SimpleCardViewItem(
                    title: '固定地点预览',
                    icon: const Icon(Icons.place_outlined),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => FixedPlacePreviewPage(preview: fixedPlace),
                      ),
                    ),
                  ),
                if (application != null)
                  SimpleCardViewItem(
                    title: '申请固定广播预演',
                    icon: const Icon(Icons.campaign_outlined),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => BroadcastApplicationPreviewPage(
                          conditions: application,
                        ),
                      ),
                    ),
                  ),
                SimpleCardViewItem(
                  title: '投稿',
                  icon: const Icon(
                    IconData(
                      0xe688,
                      fontFamily: 'discoveries',
                    ),
                    size: 24,
                    color: Colors.indigo,
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 15,
            ),
            SimpleCardView(
              items: [
                SimpleCardViewItem(
                  title: '小程序',
                  icon: const Icon(
                    IconData(
                      0xe649,
                      fontFamily: 'discoveries',
                    ),
                    size: 24,
                    color: Colors.lightGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(
              height: 15,
            ),
            SimpleCardView(
              items: [
                SimpleCardViewItem(
                  title: '设备账号',
                  icon: Icon(
                    const IconData(
                      0xe652,
                      fontFamily: 'discoveries',
                    ),
                    size: 24,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
