/* 待办 / 已办 / 发起列表页统一皮肤（与查询、我的新版界面同一视觉语言）
 * 仅调整视觉样式并清理重复控件，不改动任何业务 DOM 数据、事件与接口调用
 */
(function () {
    if (document.getElementById('th_ui_skin')) return;
    if (!document.body) {
        document.addEventListener('DOMContentLoaded', function () { applySkin(); });
        return;
    }
    applySkin();

    function applySkin() {
        if (document.getElementById('th_ui_skin')) return;
        var head = document.head || document.documentElement;
        var st = document.createElement('style');
        st.type = 'text/css';
        st.id = 'th_ui_skin';
        st.textContent = [
            /* 统一配色：中性浅灰白底 + 白卡片 + 青绿强调色，搜索与标签区不再有蓝色背景 */
            'html,body,.page{background:#F4F6F9!important;color:#1F2D3D!important;',
            'font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Microsoft YaHei",sans-serif!important}',
            '.content{padding-top:0!important}',
            '.th-top{position:relative;z-index:20;width:100%;background:#F4F6F9!important;padding:0}',

            /* 唯一搜索框：白色圆角，青绿放大镜与主按钮 */
            '.th-top .ui-search-wrap,.th-top .endSearch{display:-webkit-box!important;display:flex!important;',
            '-webkit-box-align:center;align-items:center;position:static!important;top:auto!important;',
            'width:auto!important;height:42px!important;margin:10px 12px 8px!important;',
            'padding:0 6px 0 12px!important;background:#fff!important;border:1px solid #E4EAF0!important;',
            'border-radius:10px!important;z-index:auto!important;box-shadow:none!important}',
            '.th-top .ui-searchbar{display:-webkit-box!important;display:flex!important;',
            '-webkit-box-align:center;align-items:center;-webkit-box-flex:1;flex:1;min-width:0;',
            'height:40px!important;line-height:40px!important;background:transparent!important;',
            'border:0!important;border-radius:0!important;font-size:14px!important;color:#1F2D3D!important}',
            '.th-top .ui-searchbar .fa-search{color:#165DFF!important;margin:0 8px 0 0!important;line-height:40px}',
            '.th-top .ui-searchbar-text{display:none!important}',
            '.th-top .ui-search-wrap .ui-searchbar-input{display:block!important;-webkit-box-flex:1;flex:1;',
            'min-width:0;height:40px!important;background:transparent!important;',
            'border-radius:0!important;padding-right:6px!important}',
            '.th-top .ui-search-wrap.focus .ui-searchbar,.th-top .ui-search-wrap.focus .ui-searchbar-input{',
            'background:transparent!important;height:40px!important;border-radius:0!important}',
            '.th-top .ui-searchbar-input input{width:100%!important;height:40px!important;line-height:40px!important;',
            'font-size:14px!important;color:#1F2D3D!important;background:transparent!important;',
            'border:0!important;padding:0!important;-webkit-appearance:none;appearance:none}',
            '.th-top .ui-searchbar-input input::-webkit-input-placeholder{color:#98A7BC!important}',
            '.th-top .ui-searchbar-cancel{display:block!important;margin:0 0 0 6px!important;',
            'background:#165DFF!important;color:#fff!important;border:0!important;border-radius:7px!important;',
            'padding:6px 14px!important;font-size:13px!important;font-weight:600!important;',
            'line-height:20px!important;white-space:nowrap!important}',
            '.th-top .ui-searchbar-cancel:active{background:#0B4FD9!important}',
            '.th-top .fa-icon-times,.th-top .ui-searchbar-input>.fa-times-circle{display:none!important}',

            /* 唯一状态标签栏：白底 + 青绿下划线（仅待办流程 / 已办流程） */
            '.th-top .bar-wrap{position:static!important;top:auto!important;height:auto!important;',
            'width:100%!important;background:transparent!important;z-index:auto!important;',
            '-webkit-transform:none!important;transform:none!important}',
            '.th-top .bar-wrap .bar{position:static!important;top:auto!important;height:auto!important;',
            'border:0!important;background:transparent!important}',
            '.th-top .bar-header-secondary{display:-webkit-box!important;display:flex!important;',
            'position:static!important;top:auto!important;height:44px!important;background:#fff!important;',
            'border:0!important;border-bottom:1px solid #E4EAF0!important;padding:0!important}',
            '.th-top .bar-header-secondary .tab-item{line-height:44px!important;display:-webkit-box!important;',
            'display:flex!important;-webkit-box-align:center;align-items:center;',
            '-webkit-box-pack:center;justify-content:center}',
            '.th-top .bar-header-secondary .tab-item span{display:inline-block!important;',
            'padding:12px 8px!important;font-size:14px!important;color:#6B7C93!important;',
            'border-bottom:3px solid transparent!important;line-height:19px!important}',
            '.th-top .bar-header-secondary .tab-item.active span{color:#165DFF!important;',
            'font-weight:700!important;border-bottom:3px solid #165DFF!important}',

            /* 删除重复搜索框、三标签栏、审批浮钮与自造标题头 */
            '.endSearch,#bar-tab,.top-btn,.th-head{display:none!important}',

            /* 待办 / 已办列表卡片 */
            '.my-approval{font-family:inherit!important}',
            '.my-approval nav{top:0!important;background:#fff!important;border-bottom:1px solid #E4EAF0!important}',
            '.my-approval nav .item-approval-nav{color:#6B7C93!important;font-size:13px!important}',
            '.my-approval nav .item-approval-nav.on{border-bottom:3px solid #165DFF!important;',
            'color:#165DFF!important;font-weight:700!important}',
            '.u-approval-list{padding:10px 12px 6px!important;background:transparent!important}',
            '.u-approval-list .item-wait-approval{background:#fff!important;border-radius:12px!important;',
            'border:1px solid #E4EAF0!important;margin:0 0 10px!important;',
            'box-shadow:none!important;overflow:hidden!important;position:relative!important}',
            '.u-approval-list .item-wait-approval::after{display:none!important}',
            '.u-approval-list .item-wait-approval>a{padding:13px 30px 13px 14px!important}',
            '.u-approval-list .item-wait-approval>a:active{background:#F8FAFF!important}',
            '.u-approval-list .item-wait-approval .item-wait-approval-pic{display:block!important;',
            'width:40px!important;height:40px!important;line-height:40px!important;margin-right:10px!important;',
            'border-radius:50%!important;overflow:hidden!important;flex-shrink:0;',
            'background:#EAF2FF!important;color:#0B4FD9!important;font-size:14px!important;',
            'font-weight:600!important;text-align:center!important}',
            '.u-approval-list .item-wait-approval .item-wait-approval-pic>img{width:40px!important;',
            'height:40px!important;border-radius:50%!important;display:block}',
            '.u-approval-list .item-wait-approval .cont{min-width:0;-webkit-box-flex:1;flex:1}',
            '.u-approval-list .item-wait-approval .cont .type{font-size:15px!important;font-weight:600!important;',
            'color:#1F2D3D!important;line-height:1.45!important;white-space:normal!important;',
            'text-overflow:ellipsis!important;display:-webkit-box!important;-webkit-line-clamp:2;',
            '-webkit-box-orient:vertical!important}',
            '.u-approval-list .item-wait-approval .cont .state{display:-webkit-box;display:flex;',
            '-webkit-box-align:center;align-items:center;flex-wrap:wrap;margin-top:9px!important;',
            'font-size:12px!important;color:#6B7C93!important}',
            '.u-approval-list .item-wait-approval .cont .state .author{display:inline-block;',
            'background:#EAF2FF!important;color:#0B4FD9!important;border-radius:6px!important;',
            'padding:3px 8px!important;font-weight:600!important;margin-right:8px!important}',
            /* 已办流程中「已结束」状态文字改为红色 */
            '.u-approval-list .item-wait-approval .cont .state .author.th-finished{',
            'color:#D93025!important}',
            '.u-approval-list .item-wait-approval .cont .state .dept{padding:0 8px 0 0!important;',
            'border:0!important;color:#6B7C93!important}',
            '.u-approval-list .item-wait-approval .cont .state .time{padding:0!important;',
            'margin-left:auto;color:#98A7BC!important}',
            '.u-approval-list .item-wait-approval .triangle:after,.triangle:after{',
            'border-color:#B5C4D8!important;right:14px!important}',
            '.u-approval-list .item-wait-approval .sign{border-left-color:#165DFF!important}',
            '.u-approval-list .item-wait-approval .sonContent{border-top:1px dashed #E4EAF0}',
            '.u-approval-list .item-wait-approval .footContent{color:#98A7BC!important}',
            '.u-approval-list .item-wait-approval .footContent div{color:#98A7BC!important}',

            /* 发起流程分组卡片 */
            '.content-wrap{padding:10px 12px 16px!important}',
            '.list-wrap{margin:0 0 10px!important;background:#fff!important;border-radius:12px!important;',
            'border:1px solid #E4EAF0!important;overflow:hidden!important}',
            '.list-wrap .list-title{background:#fff!important;color:#1F2D3D!important;',
            'font-size:15px!important;font-weight:600!important;padding:13px 14px!important;',
            'border-bottom:1px solid #E4EAF0!important;line-height:22px!important}',
            '.list-wrap .list-title>span{color:#1F2D3D!important}',
            '.list-wrap .list-title>i.fa-angle-down,.list-wrap .list-title>i.fa-angle-right{',
            'color:#165DFF!important;float:right;margin-left:6px}',
            '.list-wrap .spanNum{display:inline-block!important;background:#EAF2FF!important;',
            'color:#0B4FD9!important;font-size:11px!important;font-weight:600!important;',
            'border-radius:20px!important;padding:2px 9px!important;margin-left:8px!important;',
            'float:right;line-height:17px!important}',
            '.list-wrap ul{background:#fff!important}',
            '.list-wrap .list .list-pic{position:relative;display:block!important;',
            'padding:12px 34px 12px 14px!important;color:#1F2D3D!important;font-size:14px!important;',
            'text-indent:0!important;border-bottom:1px dashed #E4EAF0!important;',
            'border-radius:0!important;background:transparent!important;line-height:20px!important}',
            '.list-wrap .list:last-child .list-pic{border-bottom:0!important}',
            '.list-wrap .list .list-pic:active{background:#F8FAFF!important}',
            '.list-wrap .list .list-pic:after{content:"›";position:absolute;right:14px;top:50%;',
            'margin-top:-12px;color:#B5C4D8;font-size:20px;line-height:20px}',

            /* 空态与加载提示 */
            '.ui-notice i{display:block!important;width:68px!important;height:68px!important;',
            'line-height:68px!important;border-radius:50%!important;background:#EAF2FF!important;',
            'color:#165DFF!important;font-size:30px!important;margin:0 auto 16px!important;',
            'text-align:center!important}',
            '.ui-notice p{color:#6B7C93!important;font-size:13px!important;margin:0 auto!important;',
            'text-align:center!important}',
            '.listloading,.list-loading{color:#6B7C93!important;font-size:13px!important;',
            'background:transparent!important;text-align:center!important}',
            '.list-donetip span{color:#98A7BC!important;font-size:12px!important}',

            /* 次级底部标签栏（如仍出现） */
            '.bar-tab{background:#fff!important;border-top:1px solid #E4EAF0!important;',
            '-webkit-transform:none!important;transform:none!important}',
            '.bar-tab .tab-item.active .tab-label{color:#165DFF!important;font-weight:700!important}',
            '.bar-tab .tab-item .tab-label{color:#6B7C93!important}'
        ].join('\n');
        head.appendChild(st);

        /* 仅保留一个搜索框与一对状态标签：移除滚动吸顶搜索条、三标签栏与自造头部 */
        var endSearch = document.querySelector('.endSearch');
        if (endSearch && endSearch.parentNode) endSearch.parentNode.removeChild(endSearch);
        var navs = document.querySelectorAll('.bar-header-secondary');
        for (var n = 1; n < navs.length; n++) {
            if (navs[n].parentNode) navs[n].parentNode.removeChild(navs[n]);
        }
        var topBtns = document.querySelectorAll('.top-btn');
        for (var b = 0; b < topBtns.length; b++) {
            if (topBtns[b].parentNode) topBtns[b].parentNode.removeChild(topBtns[b]);
        }

        /* 把原有搜索栏与状态标签栏原样移入无底色容器，保留其 DOM 与事件绑定 */
        var top = document.createElement('div');
        top.className = 'th-top';
        top.id = 'thTop';

        var barWrap = document.querySelector('.bar-wrap');
        if (barWrap && barWrap.parentNode) {
            barWrap.parentNode.insertBefore(top, barWrap);
            top.appendChild(barWrap);
        } else {
            var frm = document.querySelector('.content form');
            if (frm && frm.parentNode) {
                frm.parentNode.insertBefore(top, frm);
                top.appendChild(frm);
            } else {
                var pg = document.querySelector('.page') || document.body;
                pg.insertBefore(top, pg.firstChild);
            }
        }

        /* 原待办页 88px 占位块由新头部替代，避免重复留白 */
        var mra = document.querySelector('.my-approval');
        if (mra) {
            var kids = mra.children;
            for (var i = 0; i < kids.length; i++) {
                if (kids[i].tagName === 'DIV' && /height\s*:\s*88px/i.test(kids[i].getAttribute('style') || '')) {
                    kids[i].style.height = '0px';
                }
            }
            var nv = mra.querySelector('nav');
            if (nv) nv.style.top = top.offsetHeight + 'px';
        }
        var ld = document.getElementById('listloading');
        if (ld) ld.style.top = (top.offsetHeight + 6) + 'px';

        /* 已办流程的「已结束」状态文字标红，只加 class，不改动文字与 DOM 结构 */
        function markFinished() {
            var authors = document.querySelectorAll('.u-approval-list .state .author');
            for (var i = 0; i < authors.length; i++) {
                var a = authors[i];
                if ((a.textContent || '').replace(/\s+/g, '') !== '已结束') continue;
                if (a.className.indexOf('th-finished') < 0) a.className += ' th-finished';
            }
        }
        markFinished();
        var finTries = 0;
        var finTimer = setInterval(function () {
            markFinished();
            if (++finTries >= 25) clearInterval(finTimer);
        }, 800);
        if (window.MutationObserver) {
            var finPending = false;
            new MutationObserver(function () {
                if (finPending) return;
                finPending = true;
                setTimeout(function () { finPending = false; markFinished(); }, 150);
            }).observe(document.documentElement || document.body, { childList: true, subtree: true });
        }
    }
})();
