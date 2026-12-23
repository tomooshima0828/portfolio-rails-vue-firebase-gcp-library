<template>
  <!-- 飾りなので、読み上げソフトには読ませない(aria-hidden)。何の数か、何のボタンかは、置く側の文字で伝える -->
  <svg class="bookmark-icon" viewBox="0 0 24 24" aria-hidden="true">
    <path d="M6 3h12v18l-6-4.5L6 21z" />
  </svg>
</template>

<style scoped>
/* 大きさと線の色を、置いた場所の文字に合わせる(1em は文字の大きさ、currentColor は文字の色) */
.bookmark-icon {
  width: 1.1em;
  height: 1.1em;
  margin-right: 0.3em;
  vertical-align: -0.15em;
  fill: none;
  stroke: currentColor;
  stroke-width: 2;
  stroke-linejoin: round;
}
</style>
