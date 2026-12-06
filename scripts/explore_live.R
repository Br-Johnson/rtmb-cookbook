## explore_live(): put an interactive plot from episodes/files/explore.R on a lesson page.
## An episode calls it in a hidden chunk (echo=FALSE, results='asis'). sandpaper knits the
## episodes in site/built, so the chunk reads this file as ../../scripts/explore_live.R.
##
## It saves the plot as fig/<episode>-rendered-explore-<name>.html, with the plotly files in
## fig/explore-lib (one copy for all plots), and prints the screenshot fig/explore-<name>.png as
## a link to that page. A script then puts the page in a frame where the screenshot is. A reader
## without JavaScript keeps the screenshot and the link.
##   p      the plot                      call   the code that makes it, for the caption
##   title  a short name for the frame    alt    what the screenshot shows
explore_live <- function(p, name, call, title, alt, width = 640) {
  esc  <- function(x) htmltools::htmlEscape(x, attribute = TRUE)
  page <- paste0("fig/", tools::file_path_sans_ext(knitr::current_input()), "-rendered-explore-", name, ".html")
  p$sizingPolicy$browser$padding <- 0                          # the plot fills its frame
  htmlwidgets::saveWidget(p, page, selfcontained = FALSE, libdir = "explore-lib", title = title)
  cat(sprintf('
```{=html}
<figure>
<a class="explore-live" href="%s" title="%s" data-height="%s"><img src="fig/explore-%s.png" alt="%s" class="figure mx-auto d-block" style="width: 100%%; max-width: %spx;"></a>
<figcaption>The plot that <code>%s</code> makes. It is live: try it here, or <a href="%s">open it in its own page</a>.</figcaption>
</figure>
<script>
document.querySelectorAll("a.explore-live").forEach(function (a) {
  var frame = document.createElement("iframe");
  frame.title = a.title;
  frame.loading = "lazy";
  frame.style.cssText = "display: block; width: 100%%; min-width: 672px; max-width: 760px; margin: 0 auto; border: 0; height: " + a.dataset.height + "px;";
  frame.src = a.href;
  var box = document.createElement("div");                    // on a narrow screen the plot moves sideways
  box.style.overflowX = "auto";
  box.appendChild(frame);
  var text = document.createElement("span");                  // the description, for screen readers
  text.className = "visually-hidden";
  text.textContent = a.firstElementChild.alt;
  a.replaceWith(box, text);
});
</script>
```
', page, esc(title), p$height, name, esc(alt), width, htmltools::htmlEscape(call), page))
}
