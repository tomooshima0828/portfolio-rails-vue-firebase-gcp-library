<template>
  <!-- 飾りなので、読み上げソフトには読ませない(BookmarkIcon.vue と同じ) -->
  <svg class="plus-icon" viewBox="0 0 24 24" aria-hidden="true">
    <path d="M12 4v16M4 12h16" />
  </svg>
</template>

<style scoped>
/* 大きさと線の色を、置いた場所の文字に合わせる(BookmarkIcon.vue と同じ) */
.plus-icon {
  width: 1em;
  height: 1em;
  margin-right: 0.3em;
  vertical-align: -0.125em;
  fill: none;
  stroke: currentColor;
  stroke-width: 3;
  stroke-linecap: round;
}
</style>
