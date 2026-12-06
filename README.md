# 又一声 · One More Echo

听锣，踩拍，掷石。上回送进接应棚的平安信，木兰这次见面还记得。

[▶ 观看 89.6 秒实机宣传片](https://n3onapo.github.io/one-more-echo/pv.html)　·　[itch.io 试玩及桌面下载](https://n3onapo.itch.io/one-more-echo)　·　[备用网页试玩](https://n3onapo.github.io/one-more-echo/)　·　[下载 MP4](https://raw.githubusercontent.com/N3ONapo/one-more-echo/main/docs/ripple.mp4)

[![断桥雾蛟 · 点击观看预告片](docs/river.png)](https://n3onapo.github.io/one-more-echo/pv.html)

短片使用 12 月 6 日版游戏分段录制。木兰重逢用已有护信记忆复现，两条河岸路线展示离线规则，散场戏单来自本地模型实测。手机段为配对手柄界面。

## 试玩

用桌面浏览器打开网页版。离线演示时，在本仓库根目录执行 `python3 -m http.server 8080 --bind 127.0.0.1 --directory docs`，访问 [本机试玩](http://127.0.0.1:8080/)。需支持 WebGL 2 和 DecompressionStream。请勿直接双击 HTML。

按回车推门，选择新游戏、空票和难度。初次建议保留茶棚试拍。WASD 移动，鼠标瞄准，左键踩拍掷石，R 补匣，空格闪避，E 交互，Esc 暂停。

## 从灯市到三折戏

- 跟着提灯姑娘学拍，走进灯市长街。开场先挑赐福，清场后走右门进看棚。观察点灯顺序与桥路，留意界面标示的编排来源。
- 登船选戏。越剧《梁祝》里替英台传信，京剧《白蛇传》里看水旗辨浪，豫剧《花木兰》里护送传令兵。三折之后回到河口接最后一拍。
- 在东沟选择护人递信。下趟回织机旁与木兰交谈，观察她对上局见闻的回应。查看散场戏单，回顾本局学到的戏曲知识。

![三折收锣戏单](screenshots/bill.png)

## 运行桌面源码

使用 Godot 4.7.2 导入 [game/project.godot](game/project.godot)，完成资源导入后按 F5。入口为 game/main.tscn。核心脚本在 game/scenes 下，campaign 管理局内进度和戏单，opera 包含三折遭遇，teahouse 包含节拍和模型连接，hardware 提供手机配对。

桌面版在设置中可连接自备的本地模型服务或兼容 API。仓库没有模型权重、账号或密钥。程序记录命中与受伤、角色亲见事件和本局结果，模型在候选内选择灯谱与道路、组织角色台词、改写散场手记。连接失败时使用规则与预写文本。网页试玩使用该回退模式。

桌面版按 F8 可在可信局域网内配对手机，F9 断开。配对页为 HTTP，勿公开二维码。详见[手机操作与测试范围](phone.txt)。手机是配套控制器，安卓 USB 体感尚待实体设备验证。

![四响匣手机控制器](screenshots/phone.png)

## 版本与素材

docs 是比赛用 Godot 网页构建，已压缩引擎，loader.js 负责在浏览器内解压。仓库源码版以项目原创曲目和合成短音替代不单独分发的第三方音轨，听感会与网页及视频略有差别。参见[发行版音乐署名](docs/CREDITS.txt)和[字体许可](game/art/teahouse/ui_font/UNIFONT-LICENSE.txt)。第三方素材遵循各自授权。

宣传片配乐为《岁华流年》Fleeting Years，Music by 小逸Eiyue，来自 [Free Traditional Chinese Music Pack I](https://xiaoyi3606.itch.io/free-traditional-chinese-music-pack-i)。
