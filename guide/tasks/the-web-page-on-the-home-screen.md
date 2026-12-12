# Tasks: the web page on the home screen

[The web page](the-web-page.md) can be added to a phone's home screen, where it opens as an app of its own, called ocnus, with the donkey's head from the ocnus banner as its icon.
It opens full screen, with no browser bar, one tap away like any other app.
The page has to be served over HTTPS for that, which `tailscale serve` already does at the address `ocnus web` prints.

## Adding it

- **On an iPhone,** open the page's address in Safari, tap Share, then Add to Home Screen, and Add.
  The app fills the screen, below the phone's clock and notch, in light and in dark mode alike.
- **In Chrome,** open the page's address, then take the offer to install it: Install in the address bar on a computer, or Install app in the menu on an Android phone.
  The app opens in a window of its own, with no address bar.

The app is called ocnus on every machine, and opens the page of the machine whose address it was added from.
Each machine's page lists every machine's questions and cards (see [More than one machine](the-web-page.md#more-than-one-machine)), so one app is enough.
A tap on another machine's button beside the machine's name opens that machine's page outside the app, in the browser, since it is another address.

## What it keeps

The app keeps the page's own files on the phone, with a service worker, `web/page/sw.js`: the page itself, its code, its style, the manifest and the icons.
It never keeps anything under `/api/`, and never answers a request there itself.
Every question, card, card's view and brief is read from the Mac each time, as in a browser tab, so the app shows none of them from before.

## With the Mac out of reach

Opened with the Mac out of reach, such as asleep, away from the tailnet, or with `ocnus web` stopped, the app shows the page's own frame from what it kept, not the browser's error page.
Where the questions and the cards would be, it says that the Mac is out of reach, by the Mac's name once the page has read it, and why.
The page keeps reading as it does in a tab, so once the Mac is in reach again, the questions and the cards show at the next read, with no reload.
While the Mac is asleep, the phone may wait a while for it before it gives up on a read and the line says the Mac is out of reach.

## How an update reaches it

The app asks the Mac for each of its files first, and gives the copy it kept only when the Mac does not answer within 3 seconds, or answers with an error.
So once an update of ocnus changes the page, and `ocnus web` serves the new page, the app shows it the first time it is opened, with no reload.
It does not need to be removed and added again, and nothing has to be cleared by hand.
A server that `ocnus web start` began before the update that brought the app serves the new page from disk, but not its manifest or its icons, until `ocnus web` is restarted, so add the app once it has been.
