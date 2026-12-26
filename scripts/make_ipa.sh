#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

PRODUCTS_DIR="${1:-build/Build/Products/Release-iphoneos}"
APP_PATH="$PRODUCTS_DIR/Tingyun.app"

if [ ! -d "$APP_PATH" ]; then
  echo "❌ 找不到 $APP_PATH"
  echo "请先执行：xcodebuild -project Tingyun.xcodeproj -scheme Tingyun -configuration Release -sdk iphoneos -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build"
  exit 1
fi

if [ ! -d "$APP_PATH/PlugIns/TingyunShare.appex" ]; then
  echo "❌ Tingyun.app 中没有嵌入 TingyunShare.appex，请检查 Embed 阶段"
  exit 1
fi

rm -rf dist Payload
mkdir -p dist Payload
cp -R "$APP_PATH" Payload/Tingyun.app

# 清理 Finder 残留与（可能存在的）旧签名目录，保证产出的是未签名 IPA
find Payload -name '.DS_Store' -delete
rm -rf Payload/Tingyun.app/_CodeSignature
rm -rf Payload/Tingyun.app/PlugIns/TingyunShare.appex/_CodeSignature

# IPA 规范要求 .app 位于归档内的 Payload/ 目录下，这里从工程根打包整个 Payload 目录
( cd "$ROOT_DIR" && zip -qry dist/Tingyun.ipa Payload )
rm -rf Payload

echo "✅ 已生成 dist/Tingyun.ipa"
ls -lh dist/Tingyun.ipa
