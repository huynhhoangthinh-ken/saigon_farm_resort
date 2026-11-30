#!/bin/bash
# ==============================================================================
# SCRIPT DEPLOY SIÊU TỐC: TỰ ĐỘNG GIT PUSH & CLOUDFLARE PAGES DIRECT DEPLOY
# ==============================================================================

# 1. Đặt tên project Cloudflare Pages của website
PROJECT_NAME="saigonfarmresort"
CUSTOM_DOMAIN="saigonfarmresort.com"
export CLOUDFLARE_ACCOUNT_ID="3f8e9f507373cd9d315b6efbb8bfb026"

# 2. Lấy thông điệp commit (mặc định nếu không truyền tham số)
COMMIT_MSG="${1:-Auto update and deploy website}"

# Tự động đồng bộ data/posts.json sang js/posts-data.js nếu người dùng vừa sửa bài viết
if [ -f "data/posts.json" ]; then
    python3 -c '
import json
with open("data/posts.json") as f:
    posts = json.load(f)
with open("js/posts-data.js", "w") as f:
    data = json.dumps(posts, ensure_ascii=False, indent=2)
    f.write("const POSTS = " + data + ";\nwindow.SAIGON_POSTS = POSTS;\n")
' 2>/dev/null
fi

# Tự động cập nhật giỏ hàng, 3 trang phân khu và 36 trang chi tiết căn hộ
python3 update_listing_from_excel.py
python3 build_listing_page.py
python3 build_3_category_pages.py
python3 build_unit_pages.py

echo "🚀 [1/3] Kiểm tra và gom tất cả thay đổi (Staging)..."
git add -A

# Kiểm tra nếu có thay đổi mới commit
if git diff-index --quiet HEAD --; then
    echo "ℹ️  Không có thay đổi mới trong mã nguồn Git."
else
    echo "📦 [2/3] Đang Commit..."
    git commit -m "$COMMIT_MSG"
fi

echo "📦 [3/4] Đóng gói website chuẩn hóa (dist-site)..."
python3 -c "
import os, shutil, json

dist = 'dist-site'
if os.path.exists(dist):
    shutil.rmtree(dist)
os.makedirs(dist, exist_ok=True)

# Copy root html & meta files (thu-moi.html is deployed separately to invitation.saigonfarmresort.com)
for f in os.listdir('.'):
    if (f.endswith('.html') and f != 'thu-moi.html') or f in ['_redirects', '_headers', 'robots.txt', 'sitemap.xml', 'favicon.ico', 'app_icon_1024.png', 'app_icon_1024.jpg']:
        shutil.copy2(f, os.path.join(dist, f))

# Copy essential static web folders
folders = [
    'assets', 'css', 'js', 'data', 'bai-viet', 'listing', 'giohang', 'short',
    'introduction', 'gioithieu', 'gioi-thieu', 'investment', 'investor', 'dien-an',
    'dien-san', 'biet-phu-dien-trang', 'cam-on', 'story', 'article', 'animation', 'ung-dung'
]

# Include all 34 individual unit folders
if os.path.exists('data/listing_categories.json'):
    with open('data/listing_categories.json') as _lf:
        _cats = json.load(_lf)
    for _c in _cats:
        for _it in _c.get('items', []):
            _code = _it.get('code', '').lower()
            if _code and os.path.exists(_code):
                folders.append(_code)

for folder in folders:
    if os.path.exists(folder):
        shutil.copytree(folder, os.path.join(dist, folder))
"

echo "🖼️  Nén ảnh lớn trong dist-site..."
python3 scripts/optimize_images.py dist-site || echo "⚠️  Bỏ qua nén ảnh (cần: pip3 install Pillow)"

echo "⛅ [4/4] Đang bắn trực tiếp lên Cloudflare Pages ($PROJECT_NAME)..."
# wrangler sẽ tự so khớp mã băm và chỉ upload những file có thay đổi
npx -y wrangler pages deploy dist-site --project-name="$PROJECT_NAME" --branch=main --commit-dirty=true

# Đồng bộ luôn trang thư mời (invitation.saigonfarmresort.com)
if [ -f "deploy-invitation.sh" ]; then
    echo "📬 Đồng bộ trang thư mời (invitation.saigonfarmresort.com)..."
    bash deploy-invitation.sh
fi

echo "✅ Deploy hoàn tất siêu tốc!"
if [ -n "$CUSTOM_DOMAIN" ]; then
    echo "🌐 Website trực tuyến: https://$CUSTOM_DOMAIN"
    echo "🌐 Thư mời trực tuyến: https://invitation.saigonfarmresort.com"
fi

