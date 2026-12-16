// Header shadow once the page scrolls
(function () {
    var header = document.querySelector('.site-header');
    if (!header) return;
    function update() { header.classList.toggle('scrolled', window.scrollY > 0); }
    window.addEventListener('scroll', update, { passive: true });
    update();
})();

// Video tiles: the poster link is replaced by a playing <video> on click.
// Without JavaScript the link still opens the .mp4 file directly.
document.querySelectorAll('a[data-video]').forEach(function (link) {
    link.addEventListener('click', function (event) {
        event.preventDefault();

        // A player can't live inside a link, so the link becomes a plain <div>
        var tile = document.createElement('div');
        tile.className = link.className;
        if (link.hasAttribute('data-video-frame')) tile.setAttribute('data-video-frame', '');
        tile.append.apply(tile, link.childNodes);
        var frame = tile.hasAttribute('data-video-frame') ? tile : tile.querySelector('[data-video-frame]');

        var video = document.createElement('video');
        video.src = link.getAttribute('data-video');
        video.poster = frame.querySelector('img').getAttribute('src');
        video.controls = true;
        video.autoplay = true;
        video.playsInline = true;
        video.tabIndex = 0;
        video.setAttribute('aria-label', link.getAttribute('data-label'));
        frame.replaceChildren(video);
        tile.querySelectorAll('.sr-only').forEach(function (prefix) { prefix.remove(); });

        link.replaceWith(tile);
        video.focus();
        video.play().catch(function () {});
    });
});
