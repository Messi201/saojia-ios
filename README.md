# 扫价 iPhone 版（原生 Swift / SwiftUI）

小卖部/民宿扫码收银的 iPhone 客户端，从安卓版 v4.93 重写。首版只做「扫码收银」，界面全亮色（米白底 + 深松绿）。

## 功能
- 相机扫码加购（AVFoundation 直接出条码，不挑角度）
- 商品库里没有的条码 → 当场建档（条码、名字、卖价、进价、库存）
- 手动输条码、购物车加减、合计
- 收款：现金 / 微信 / 支付宝 / 收钱吧，现金自动算找零
- 出单扣库存（扣到 0 为止），单号 yyMMdd + 3 位序号
- 订单按天分组，新单在上；删记录不动库存（与安卓版口径一致）
- 商品页改价、改库存；搜索是「点搜才筛」

## 数据结构
全部存在 App 沙盒 `Documents/saojia-db.json`，单文件 JSON，App 重启还在。

## 编译（不需要 Mac）
`.github/workflows/build.yml` 用 GitHub Actions 的 macOS runner 编未签名 ipa：

1. `brew install xcodegen`
2. `xcodegen generate`（由 `project.yml` 生成 `SaoJia.xcodeproj`）
3. `xcodebuild -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO ...`
4. `.app` 塞进 `Payload/` 打成 `SaoJia-unsigned.ipa`，作为 artifact 上传

## 装到 iPhone
未签名 ipa 要用自己的 Apple ID 签一次名（免费账号即可）：

1. Windows 装 Sideloadly（装前先装好 iTunes / Apple Devices 驱动）
2. 手机连电脑，Sideloadly 里选 ipa、填 Apple ID
3. 手机上「设置 → 通用 → VPN与设备管理」信任该开发者；iOS 16+ 还要在「设置 → 隐私与安全性 → 开发者模式」打开
4. 免费签名 7 天到期，重新跑一次 Sideloadly 即可

## 目录
- `Sources/` SwiftUI 源码（13 个文件）
- `Assets.xcassets/` App 图标
- `project.yml` XcodeGen 工程描述
