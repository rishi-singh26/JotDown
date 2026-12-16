// Header shadow once the page scrolls
(function () {
    var header = document.querySelector('.site-header');
    if (!header) return;
    function update() { header.classList.toggle('scrolled', window.scrollY > 0); }
    window.addEventListener('scroll', update, { passive: true });
    update();
})();

// Video tiles: the poster link turns into a playing <video> on click.
// Without JavaScript the link still opens the .mp4 file directly.
document.querySelectorAll('a[data-video]').forEach(function (link) {
    link.addEventListener('click', function (event) {
        event.preventDefault();
        var frame = link.hasAttribute('data-video-frame') ? link : link.querySelector('[data-video-frame]');
        if (!frame || frame.querySelector('video')) return;
        var video = document.createElement('video');
        video.src = link.getAttribute('data-video');
        video.poster = frame.querySelector('img').getAttribute('src');
        video.controls = true;
        video.autoplay = true;
        video.playsInline = true;
        frame.replaceChildren(video);
        link.removeAttribute('href');
        video.play().catch(function () {});
    });
});
