import Foundation
import WebKit

/// 针对 H5 站点的广告清理：
/// 1. 内容拦截规则，挡掉常见的广告/统计域名
/// 2. 注入 JS，定期清扫固定定位的浮层、外部 iframe、弹窗
enum AdBlocker {

    // MARK: - 内容拦截规则

    private static let ruleJSON = """
    [
      {"trigger":{"url-filter":".*doubleclick\\\\.net.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*googlesyndication\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*googleadservices\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*adservice\\\\.google.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*umeng\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*cnzz\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*51\\\\.la.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*hm\\\\.baidu\\\\.com.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*guanggao.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*tuiguang.*"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"/ad(s)?/"},"action":{"type":"block"}},
      {"trigger":{"url-filter":"-ad-"},"action":{"type":"block"}},
      {"trigger":{"url-filter":".*\\\\/adview.*"},"action":{"type":"block"}}
    ]
    """

    private static var compiled: WKContentRuleList?

    static func install(on controller: WKUserContentController) {
        controller.addUserScript(WKUserScript(source: cleanerJS,
                                              injectionTime: .atDocumentEnd,
                                              forMainFrameOnly: false))

        guard compiled == nil else {
            if let compiled { controller.add(compiled) }
            return
        }
        WKContentRuleListStore.default()?.compileContentRuleList(
            forIdentifier: "h5-adblock",
            encodedContentRuleList: ruleJSON
        ) { list, _ in
            guard let list else { return }
            compiled = list
            DispatchQueue.main.async { controller.add(list) }
        }
    }

    // MARK: - DOM 清理

    private static let cleanerJS = """
    (function () {
      if (window.__adCleanerLoaded) return;
      window.__adCleanerLoaded = true;

      var AD_WORDS = /(^|[-_\\s])(ad|ads|advert|adv|gg|guanggao|tuiguang|pop|popup|download|banner|promo|sponsor)([-_\\s]|$)/i;

      function looksLikeAd(el) {
        var idc = (el.id || '') + ' ' + (el.className || '');
        if (typeof idc !== 'string') return false;
        if (AD_WORDS.test(idc)) return true;
        if (el.getAttribute && el.getAttribute('data-ad')) return true;
        return false;
      }

      function remove(el) {
        try { el.remove(); } catch (e) { try { el.style.display = 'none'; } catch (e2) {} }
      }

      function cleanOverlays() {
        var vh = window.innerHeight, vw = window.innerWidth;

        // 1. 固定定位的浮层，只要不是播放器的一律清掉
        var all = document.querySelectorAll('div,section,aside,iframe');
        for (var i = 0; i < all.length; i++) {
          var el = all[i];
          if (el.tagName === 'VIDEO') continue;
          if (el.querySelector && el.querySelector('video')) continue;

          var st;
          try { st = getComputedStyle(el); } catch (e) { continue; }
          if (!st) continue;

          var isFixed = st.position === 'fixed';
          var isIframe = el.tagName === 'IFRAME';

          if (isIframe) {
            try {
              var src = el.src || '';
              if (src && src.indexOf('http') === 0) {
                var host = new URL(src).host;
                if (host !== location.host) remove(el);
              }
            } catch (e) {}
            continue;
          }

          if (!isFixed) continue;
          if (st.display === 'none' || st.visibility === 'hidden') continue;

          var r = el.getBoundingClientRect();
          var area = r.width * r.height;
          var screenArea = vw * vh;
          var big = area > screenArea * 0.25;

          var adish = looksLikeAd(el);
          // 大面积浮层 + 含图/iframe 且盖在页面上 → 广告
          var heavy = big && r.width < vw * 0.98 && (el.querySelector('img,iframe,canvas'));

          // 小面积且贴着屏幕边缘 → 角标广告
          var corner = area < screenArea * 0.10 && area > 400 && (el.querySelector('img,iframe'));

          if (adish || heavy || corner) remove(el);
        }
      }

      function killPopups() {
        try { window.open = function () { return null; }; } catch (e) {}
        var els = document.querySelectorAll('a');
        for (var i = 0; i < els.length; i++) {
          try { els[i].target = '_self'; } catch (e) {}
        }
      }

      var scheduled = false;
      function schedule() {
        if (scheduled) return;
        scheduled = true;
        setTimeout(function () {
          scheduled = false;
          cleanOverlays();
          killPopups();
        }, 300);
      }

      try {
        new MutationObserver(schedule).observe(document.documentElement, {
          childList: true, subtree: true, attributes: true, attributeFilter: ['style', 'class']
        });
      } catch (e) {}

      setInterval(function () { cleanOverlays(); killPopups(); }, 1500);
      setTimeout(function () { cleanOverlays(); killPopups(); }, 800);
      setTimeout(function () { cleanOverlays(); killPopups(); }, 3000);
    })();
    """
}
