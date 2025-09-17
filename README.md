# Blind Date A Book

This repository is a port of the original version to [Gleam] and the
[lustre] framework, inspired in various capacities by [Keith] and
[Nick]. It was developed in pursuit of a "SwiftUI for the web" and a way
of building web apps in-line with [Benji's Rule of Frameworks]—and, with
some nuance that I will elucidate in my talk at [Recurse] on August 15th
(which will hopefully make it to the web eventually), this was broadly
successful.

It also swaps Shopify for [Stripe] which I anticipate should save me
~$500 a year.

I have preserved the original README largely unmodified below:

---

This idea was hammered in to my head, first by a display case at Barnes
and Noble and then ultimately by [a table] at [Telescope Coffee]. This
time my excuse to make it is a combination of winter break and [public
commitment].

> If you only read the books that everyone else is reading, you can only
> think what everyone else is thinking.
> -- Haruki Murakami

## Thoughts

I was deeply confused by the lack of digital equivalent to the physical
book stands, which I thought had a sweet charm to them. Surely ordering
books is a solved digital problem—I mean, that's what Amazon was founded
on—and a custom frontend that just displays things differently is a
trifling project.

The hyperscaling version of this project would look something like this:

1. Scrape books from [some list]
2. Have a generative model write summaries based on a set of examples
3. Display on sexy website
4. Have Amazon deliver book to user's house

Turns out, shockingly, it's hard to buy things with code. So we're
making it [personal]:

1. A list of books chosen by myself, my family, and my best friends.
2. Descriptions we wrote.
3. The website is still sexy.
4. It sends you to ~~Shopify~~ Stripe where you buy *Book #X*.
5. I see that, go buy the real book, and send it your way.

More of a sensitive touch. Check out [the writeup] on my website and go
[find your next read]!

[Gleam]: https://gleam.run/
[lustre]: https://hexdocs.pm/lustre/index.html
[Keith]: https://keithfrost.github.io/
[Nick]: https://nicknoble.works/
[Benji's Rule of Frameworks]: https://fosstodon.org/@FIGBERT/113683895559149910
[Recurse]: https://www.recurse.com/scout/click?t=0d85c06dc14f97552f2130471d4e3086
[Stripe]: https://stripe.com/payments/checkout
[a table]: server/static/cafe.jpg
[Telescope Coffee]: https://www.telescopecoffee.com
[public commitment]: https://fosstodon.org/@FIGBERT/113694581238333984
[some list]: https://news.ycombinator.com/item?id=22371436
[personal]: https://bsky.app/profile/andy.works/post/3lclb4jvle72u
[the writeup]: https://figbert.com/projects/blind-date-a-book/
[find your next read]: https://blinddateabook.com/
