# Sabeelak film: voiceover script

Record one file per line, in each language. Leave a little silence at the start and end; it gets trimmed.
Each line must fit in its **max length**, or it will run into the next sound.

| # | Starts at | Max length | English | العربية |
|---|---|---|---|---|
| 1 | 0:00.6 | 4.0 s | Sabeelak is your path through the day. | سبيلُك، طريقُك خلالَ يومِك. |
| 2 | 0:05.6 | 3.2 s (adhan follows) | Prayer times, and the adhan. | مواقيتُ الصلاة، والأذان. |
| 3 | 0:14.2 | 2.7 s (recitation follows) | The Quran, page by page. | القرآنُ، صفحةً صفحة. |
| 4 | 0:23.1 | 3.4 s | And a quiet check of what you have memorised. | ومراجعةٌ هادئةٌ لما حفظت. |
| 5 | 0:26.6 | 7 s | Morning adhkar. The Names of Allah. A hadith. A lesson for a child. | أذكارُ الصباح. أسماءُ اللهِ الحسنى. حديث. ودرسٌ للصغار. |
| 6 | 0:41.0 | 7 s (Al-Mulk follows) | Ramadan. Friday. A night that fades softly. | رمضان. الجمعة. وليلةٌ تهدأُ برفق. |
| 7 | 0:53.0 | 4.8 s | No ads. No account. Yours, on your phone. | بلا إعلانات. بلا حساب. لك أنت، على هاتفك. |
| 8 | 0:58.0 | 1.8 s | Sabeelak. Your path. | سبيلُك. طريقُك. |

## Files

Name them `vo1` … `vo8` and put them in `audio/en/` and `audio/ar/`, replacing the computer-voice files.
Any format works (wav, mp3, m4a). To convert one to the trimmed `.m4a` the film loads:

```bash
ffmpeg -i vo1.wav -af "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,loudnorm=I=-16" -c:a aac -b:a 96k vo1.m4a
```

To change when a line starts, edit its `t` in `CLIPS` in `index.html`.
