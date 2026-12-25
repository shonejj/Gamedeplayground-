# What others found out about weather, light, wind and sound

For [02-weather-and-clouds.md](../02-weather-and-clouds.md) and [03-sound.md](../03-sound.md). The right column is what to build, not what is there.

What people who made good outdoor games and people who study mountains say. Read through a search only, in December 2026: most of these pages could not be opened from the machine this was written on.

| Finding | What to build |
|---|---|
| Fog is not one colour. It is warm towards the sun and blue away from it, and thicker low down ([Quilez: fog](https://iquilezles.org/articles/fog/)) | Haze has a height, a colour for each mood, and takes on the sunlight when you look that way |
| Layers of differently coloured haze make a flat view deep ([on Firewatch](https://blogs.ulster.ac.uk/bethbuchanan/2021/03/05/ixd104-further-looking-into-the-art-of-firewatch), [80.lv](https://80.lv/articles/creating-the-world-of-firewatch)) | Each ridge further away is a step lighter and bluer, and the sea of clouds puts a bright layer between them |
| Light and weather carry the mood, with few colours at a time ([Alto's Odyssey](https://www.redbull.com/ca-en/altos-odyssey-ios-launch-interview)) | Five moods, each a short list of colours and strengths, that melt into each other over a minute and a half |
| After sunset the valley lies in blue shade while the last red light still reaches high snow ([alpenglow](https://en.wikipedia.org/wiki/Alpenglow), [belt of Venus](https://en.wikipedia.org/wiki/Belt_of_Venus)) | Sunlight has a second colour above a certain height, and that line climbs in the evening |
| Wind in Ghost of Tsushima is one thing that moves grass, cloth, ropes and thousands of particles together ([PlayStation blog](https://blog.playstation.com/2021/01/12/how-stunning-visual-effects-bring-ghost-of-tsushima-to-life/), [GDC talk](https://gdcvault.com/play/1027350/Blowing-from-the-West-Simulating)) | `land/wind.gd` and `land/wind.gdshaderinc` hold the same few lines. Trees, flags, blowing snow and sound all ask them |
| A gust has to travel: what stands upwind moves first ([wind you can see](https://alexlaverty.github.io/blog/wind-you-can-see/)) | Gusts are waves that run downwind over the whole mountain |
| Wind speeds up over a crest, and snow leaves it as a plume that settles on the lee side ([Föhn and Meister](https://www.cambridge.org/core/journals/annals-of-glaciology/article/distribution-of-snow-drifts-on-ridge-slopes-measurements-and-theoretical-approximations/36FCDF2DA3CEDD8A782ACC7E91B7727D)) | Snow blows only off high crests, only in gusts, and only downwind |
| Alpine choughs soar in rising air along cliffs and come to huts ([Alpine chough](https://en.wikipedia.org/wiki/Alpine_chough)) | They circle where warm air rises, so they show where the wing will climb |
| Background sound is a bed that runs all the time, with single sounds now and then on top ([GDC: ambience of Ghost of Tsushima](https://www.gdcvault.com/play/1026976/contactUs), [Splice](https://splice.com/blog/audio-soundscape-for-video-games)) | One bed for each kind of place, and rare single sounds with a place in the world |
| Fresh snow swallows more than half of the sound that reaches it, high tones most ([why it is quiet](https://www.accuweather.com/en/weather-news/why-does-it-become-so-quiet-after-a-fresh-snowfall/70000676)) | Snowfall makes everything far away quieter and duller |
| In a sheet of ice high tones travel faster than low ones, so a crack far away arrives as a falling chirp ([Live Science](https://livescience.com/48309-acoustics-of-ice-skipping-rocks.html)) | That is how the lake sings |
| Wind noise is filtered noise whose colour, not only its loudness, follows the speed ([Farnell: wind](https://mitp-content-server.mit.edu/books/content/sectbyfn/books_pres_0/8375/designing_sound.zip/practical18.html)) | A calm and a strong wind loop, mixed by the gust that is passing you |

