// Made from internal/web/waqf.json: UPDATE_WAQF=1 go test ./internal/web -run TestWaqfText
// dart format off
const waqfJson = r'''
{
 "source": "Written by the owner in Indonesian, 2026-12-24; English translated from it by Claude. The name of U+06D9 and the note on U+06DC were written by Claude and wait for the ustadz. Not reviewed by an ustadz.",
 "intro": {
  "id": "Tanda waqaf adalah simbol dalam mushaf Al-Qur'an yang menunjukkan kapan pembaca dianjurkan, boleh, atau dilarang berhenti sejenak untuk menjaga keutuhan makna ayat. Kebalikannya adalah washal, yaitu menyambungkan bacaan.",
  "en": "Waqf signs are symbols in the mushaf that show when a reader is advised, allowed or forbidden to stop for a moment, so that the meaning of the ayah stays whole. The opposite is wasl: joining the recitation without stopping."
 },
 "advice": {
  "stop": {
   "id": "Harus berhenti",
   "en": "Must stop"
  },
  "rather-stop": {
   "id": "Utamakan berhenti",
   "en": "Better to stop"
  },
  "either": {
   "id": "Boleh berhenti atau lanjut",
   "en": "Stop or continue"
  },
  "rather-go": {
   "id": "Utamakan lanjut",
   "en": "Better to continue"
  },
  "go": {
   "id": "Jangan berhenti, lanjutkan",
   "en": "Do not stop, continue"
  },
  "pause": {
   "id": "Jeda tanpa napas",
   "en": "Pause without a breath"
  },
  "same": {
   "id": "Ikuti tanda sebelumnya",
   "en": "Same as the sign before"
  }
 },
 "signs": [
  {
   "code": 1752,
   "mark": "م",
   "advice": "stop",
   "name": {
    "id": "Waqaf Lazim",
    "en": "Waqf Lazim"
   },
   "text": {
    "id": "Wajib berhenti karena maknanya sudah tuntas.",
    "en": "You must stop, because the meaning is complete."
   }
  },
  {
   "code": 1751,
   "mark": "قلى",
   "advice": "rather-stop",
   "name": {
    "id": "Waqaf Aula",
    "en": "Waqf Awla"
   },
   "text": {
    "id": "Berhenti lebih utama daripada melanjutkan.",
    "en": "Stopping is better than continuing."
   }
  },
  {
   "code": 1754,
   "mark": "ج",
   "advice": "either",
   "name": {
    "id": "Waqaf Jaiz",
    "en": "Waqf Jaiz"
   },
   "text": {
    "id": "Boleh berhenti maupun melanjutkan bacaan.",
    "en": "You may stop or continue."
   }
  },
  {
   "code": 1755,
   "mark": "∴",
   "advice": "either",
   "label": {
    "id": "Berhenti di salah satu saja",
    "en": "Stop at only one of the two"
   },
   "name": {
    "id": "Waqaf Mu'anaqah (Muraqabah)",
    "en": "Waqf Mu'anaqah (Muraqabah)"
   },
   "text": {
    "id": "Berhenti di salah satu tanda titik tiga saja, jangan di keduanya.",
    "en": "The three dots come in pairs. Stop at one of them, not at both."
   }
  },
  {
   "code": 1750,
   "mark": "صلى",
   "advice": "rather-go",
   "name": {
    "id": "Washal Aula",
    "en": "Wasl Awla"
   },
   "text": {
    "id": "Melanjutkan bacaan lebih utama daripada berhenti.",
    "en": "Continuing is better than stopping."
   }
  },
  {
   "code": 1753,
   "mark": "لا",
   "advice": "go",
   "name": {
    "id": "La Waqfa (Waqaf Mamnu')",
    "en": "La Waqfa (Waqf Mamnu')"
   },
   "text": {
    "id": "Dilarang berhenti di tengah ayat (jika kehabisan napas, ulangi dari bagian yang sesuai; di akhir ayat umumnya boleh berhenti).",
    "en": "Do not stop in the middle of an ayah. If you run out of breath, go back to a suitable place and read on from there. At the end of an ayah you may generally stop."
   }
  },
  {
   "code": 1756,
   "mark": "س",
   "advice": "pause",
   "name": {
    "id": "Saktah",
    "en": "Saktah"
   },
   "text": {
    "id": "Berhenti sejenak tanpa mengambil napas, lalu lanjutkan bacaan (dalam riwayat Hafs 'an 'Ashim ada 4 tempat, seperti QS Al-Kahfi 1–2 dan QS Yasin 52).",
    "en": "Pause for a moment without taking a breath, then continue. The reading of Hafs from Asim has 4 such places, such as Al-Kahf 1–2 and Ya-Sin 52."
   },
   "note": {
    "id": "Empat tempat itu adalah 18:1, 36:52, 75:27, dan 83:14. Mushaf ini juga mencetak sin kecil pada 69:28: di sana, jika bacaan disambung, saktah adalah salah satu dari dua cara baca yang dibolehkan. Pada 2:245 dan 7:69 sin kecil menempel pada huruf shad dan menunjukkan bahwa huruf itu dibaca sin. Itu bukan tanda saktah, jadi tidak dihitung di sini.",
    "en": "The four places are 18:1, 36:52, 75:27 and 83:14. This mushaf also prints the small sin at 69:28: there, when the recitation is joined, saktah is one of two allowed readings. At 2:245 and 7:69 the small sin sits on the letter sad and shows that it is read as sin. That is not a saktah sign, so it is not counted here."
   }
  }
 ],
 "moreTitle": {
  "id": "Tanda waqaf tambahan",
  "en": "More waqf signs"
 },
 "moreAbout": {
  "id": "Tanda berikut dipakai pada sistem mushaf tertentu, dan tidak tercetak di mushaf ini.",
  "en": "These signs are used in some other mushafs. They are not printed in this one."
 },
 "more": [
  {
   "mark": "ط",
   "advice": "rather-stop",
   "name": {
    "id": "Mutlaq",
    "en": "Mutlaq"
   },
   "text": {
    "id": "Dianjurkan/diharuskan berhenti.",
    "en": "Stopping is advised or required."
   }
  },
  {
   "mark": "قف",
   "advice": "rather-stop",
   "name": {
    "id": "Qif",
    "en": "Qif"
   },
   "text": {
    "id": "Dianjurkan berhenti.",
    "en": "Stopping is advised."
   }
  },
  {
   "mark": "ز",
   "advice": "rather-go",
   "name": {
    "id": "Mujawwaz",
    "en": "Mujawwaz"
   },
   "text": {
    "id": "Boleh berhenti, tetapi lebih baik melanjutkan.",
    "en": "You may stop, but continuing is better."
   }
  },
  {
   "mark": "ص",
   "advice": "rather-go",
   "name": {
    "id": "Murakhkhas",
    "en": "Murakhkhas"
   },
   "text": {
    "id": "Boleh berhenti karena darurat napas, lebih utama melanjutkan.",
    "en": "You may stop if you run out of breath, but continuing is better."
   }
  },
  {
   "mark": "ق",
   "advice": "rather-go",
   "name": {
    "id": "Qila",
    "en": "Qila"
   },
   "text": {
    "id": "Lebih baik melanjutkan, meski berhenti diperbolehkan.",
    "en": "Continuing is better, although stopping is allowed."
   }
  },
  {
   "mark": "ك",
   "advice": "same",
   "name": {
    "id": "Kadzalik",
    "en": "Kadhalik"
   },
   "text": {
    "id": "Mengikuti hukum waqaf sebelumnya.",
    "en": "Follows the rule of the waqf sign before it."
   }
  }
 ],
 "kindsTitle": {
  "id": "Jenis waqaf berdasarkan hubungan makna",
  "en": "Kinds of stopping, by how the meanings connect"
 },
 "kinds": [
  {
   "name": {
    "id": "Tamm (sempurna)",
    "en": "Tamm (complete)"
   },
   "text": {
    "id": "Tidak terikat makna dengan setelahnya.",
    "en": "The meaning does not depend on what follows."
   }
  },
  {
   "name": {
    "id": "Kafi (memadai)",
    "en": "Kafi (sufficient)"
   },
   "text": {
    "id": "Secara lafaz cukup, tapi masih ada kaitan makna dengan ayat/kalimat berikutnya.",
    "en": "The wording is complete, but the meaning is still connected to the next ayah or sentence."
   }
  },
  {
   "name": {
    "id": "Hasan (baik)",
    "en": "Hasan (good)"
   },
   "text": {
    "id": "Maknanya cukup, namun secara susunan bacaan masih berhubungan dengan setelahnya.",
    "en": "The meaning is enough, but the sentence is still tied to what follows."
   }
  },
  {
   "name": {
    "id": "Qabih (buruk)",
    "en": "Qabih (bad)"
   },
   "text": {
    "id": "Memutus bacaan sehingga merusak atau mengubah arti (perlu dihindari).",
    "en": "It cuts the recitation so that the meaning is damaged or changed. Avoid it."
   }
  }
 ]
}
''';
