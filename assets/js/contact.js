(function () {
  var entries = {
    work: {
      k: [74, 113, 47, 99, 25],
      b: [43, 31, 75, 17, 124, 35, 95, 64, 15, 120, 56, 49, 72, 14, 120, 35, 29, 1, 0, 118, 39]
    },
    academic: {
      k: [59, 93, 20, 110, 39],
      b: [90, 51, 112, 28, 66, 82, 115, 123, 2, 70, 73, 29, 97, 12, 69, 88, 49, 97, 4, 9, 73, 50]
    }
  };

  function decode(entry) {
    var out = '';
    for (var i = 0; i < entry.b.length; i++) {
      out += String.fromCharCode(entry.b[i] ^ entry.k[i % entry.k.length]);
    }
    return out;
  }

  document.addEventListener('click', function (event) {
    var btn = event.target.closest('[data-contact-key]');
    if (!btn) return;

    var key = btn.getAttribute('data-contact-key');
    var entry = entries[key];
    if (!entry) return;

    var address = decode(entry);
    var link = document.createElement('a');
    link.href = 'mailto:' + address;
    link.textContent = address;
    link.className = 'meta-mono';

    btn.replaceWith(link);
  });
})();
