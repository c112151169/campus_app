import json
import re
import requests
import urllib3
from bs4 import BeautifulSoup
from urllib.parse import urljoin

urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

OUTPUT_PATH = "assets/data/campus_data.json"

HEADERS = {
    "User-Agent": "Mozilla/5.0"
}

# 資料來源
NKUST_NEWS_URL = "https://news.nkust.edu.tw/"
ACAD_URL = "https://acad.nkust.edu.tw/"
DBA_URL = "https://dba.nkust.edu.tw/"

IGNORE_WORDS = [
    "首頁", "網站導覽", "ENGLISH", "English", "Language",
    "登入", "搜尋", "關鍵字", "聯絡我們", "Mail",
    "高雄科技大學", "國立高雄科技大學",
    "企管EMBA", "前言", "沿革", "現況",
    "特色及教育目標", "系所簡介", "系所成員",
    "課程資訊", "招生資訊", "學術成果",
    "榮譽榜", "影音專區", "規章要點",
    "下載專區", "粉絲專頁", "系友專區"
]

ACTIVITY_KEYWORDS = [
    "活動", "講座", "演講", "競賽", "研習",
    "展覽", "說明會", "工作坊", "報名", "徵件"
]

ACADEMIC_KEYWORDS = [
    "教務", "選課", "課程", "成績", "學分",
    "考試", "畢業", "註冊", "加退選", "暑修"
]

DEPT_KEYWORDS = [
    "公告", "活動", "演講", "講座", "競賽",
    "研討會", "招生", "徵才", "專題", "報名"
]


def clean_text(text):
    return " ".join(text.strip().split())


def is_valid_title(title):
    if not title:
        return False

    if len(title) < 8:
        return False

    if len(title) > 120:
        return False

    if any(word in title for word in IGNORE_WORDS):
        return False

    return True


def get_soup(url):
    response = requests.get(
        url,
        headers=HEADERS,
        timeout=15,
        verify=False
    )
    response.encoding = "utf-8"
    return BeautifulSoup(response.text, "html.parser")


def extract_date(text):
    match = re.search(r"20\d{2}[-/年.]\d{1,2}[-/月.]\d{1,2}", text)
    if match:
        return match.group(0).replace("年", "-").replace("月", "-").replace("/", "-").replace(".", "-")
    return "未提供日期"


def get_content(url):
    try:
        soup = get_soup(url)

        # 移除容易抓錯的區塊
        for tag in soup(["script", "style", "nav", "header", "footer"]):
            tag.decompose()

        selectors = [
            ".ptcontent",
            ".mpcontent",
            ".page_content",
            ".content",
            ".content_area",
            ".news_content",
            ".main_content",
            ".module-content",
            ".mcont",
            "article",
            "main"
        ]

        for selector in selectors:
            section = soup.select_one(selector)

            if section:
                text = section.get_text(separator="\n", strip=True)

                if len(text) > 80:
                    return text[:1200]

        paragraphs = []

        for p in soup.find_all(["p", "div"]):
            text = clean_text(p.get_text())

            if len(text) >= 30:
                if not any(word in text for word in ["本網站著作權", "電話", "E-mail", "地址"]):
                    paragraphs.append(text)

        if paragraphs:
            return "\n\n".join(paragraphs[:5])[:1200]

        return "此頁面未擷取到詳細內容。"

    except Exception as e:
        return f"內容擷取失敗：{e}"


def crawl_links(base_url, limit=20, required_keywords=None):
    soup = get_soup(base_url)

    items = []
    used_titles = set()
    used_links = set()

    for a in soup.find_all("a"):
        title = clean_text(a.get_text())
        href = a.get("href")

        if not is_valid_title(title):
            continue

        if not href:
            continue

        if required_keywords:
            if not any(keyword in title for keyword in required_keywords):
                continue

        link = urljoin(base_url, href)

        if link in used_links:
            continue

        if title in used_titles:
            continue

        if "nkust.edu.tw" not in link:
            continue

        used_titles.add(title)
        used_links.add(link)

        content = get_content(link)
        date = extract_date(title + " " + content)

        items.append({
            "title": title,
            "date": date,
            "content": content + f"\n\n資料來源：{link}"
        })

        if len(items) >= limit:
            break

    return items


def filter_items(items, keywords, limit=8):
    result = []
    used = set()

    for item in items:
        title = item["title"]
        text = title + item["content"]

        if title in used:
            continue

        if any(keyword in text for keyword in keywords):
            result.append(item)
            used.add(title)

        if len(result) >= limit:
            break

    return result


def remove_titles(items, remove_titles_set, limit=8):
    result = []

    for item in items:
        if item["title"] not in remove_titles_set:
            result.append(item)

        if len(result) >= limit:
            break

    return result


def main():
    print("開始爬取 NKUST 資料...")

    # 校級新聞
    all_news = crawl_links(NKUST_NEWS_URL, limit=30)

    # 活動先從新聞中篩出
    activities = filter_items(all_news, ACTIVITY_KEYWORDS, limit=8)
    activity_titles = {item["title"] for item in activities}

    # 公告排除活動，避免重複
    announcements = remove_titles(all_news, activity_titles, limit=8)

    # 教務資訊
    academic = crawl_links(
        ACAD_URL,
        limit=12,
        required_keywords=ACADEMIC_KEYWORDS
    )[:8]

    # 系所公告：用企管系網站，但只抓符合系所公告關鍵字的項目
    department_news = crawl_links(
        DBA_URL,
        limit=20,
        required_keywords=DEPT_KEYWORDS
    )[:8]

    # 行事曆先用固定資料，避免抓到首頁雜訊
    calendar = [
        {
            "title": "第二學期開學日",
            "date": "2026-02-18",
            "content": "第二學期正式開始上課。"
        },
        {
            "title": "加退選截止日",
            "date": "2026-02-26",
            "content": "請於期限內完成課程加退選作業。"
        },
        {
            "title": "期中考週",
            "date": "2026-04-20",
            "content": "期中考週開始，請同學留意各科考試時間與地點。"
        },
        {
            "title": "期末考週",
            "date": "2026-06-22",
            "content": "期末考週開始，請同學提前準備。"
        }
    ]

    data = {
        "公告": announcements,
        "行事曆": calendar,
        "活動": activities,
        "教務資訊": academic,
        "系所公告": department_news
    }

    with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)

    print("完成！已產生 assets/data/campus_data.json")
    print(f"公告：{len(data['公告'])} 筆")
    print(f"行事曆：{len(data['行事曆'])} 筆")
    print(f"活動：{len(data['活動'])} 筆")
    print(f"教務資訊：{len(data['教務資訊'])} 筆")
    print(f"系所公告：{len(data['系所公告'])} 筆")


if __name__ == "__main__":
    main()