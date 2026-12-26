<script setup>
import { onMounted, ref } from 'vue';

// Tarjeta descartable para organizadores. Al cerrarla no vuelve a aparecer en este navegador.
const STORAGE_KEY = 'miliga:facec-card-dismissed';
const FACEC_URL = 'https://www.facec.ec/?utm_source=miliga&utm_medium=panel&utm_campaign=organizadores';

// Oculta hasta montar: localStorage no existe en SSR y así no parpadea si ya se cerró
const visible = ref(false);

onMounted(() => {
    try {
        visible.value = localStorage.getItem(STORAGE_KEY) !== '1';
    } catch (e) {
        visible.value = true;
    }
});

const dismiss = () => {
    visible.value = false;
    try {
        localStorage.setItem(STORAGE_KEY, '1');
    } catch (e) {}
};
</script>

<template>
    <aside v-if="visible" aria-label="Facturación electrónica para tu liga"
        class="relative rounded-xl bg-white dark:bg-slate-800/60 border border-gray-200 dark:border-white/[0.06] p-4 pr-11">
        <button type="button" @click="dismiss" aria-label="Cerrar y no volver a mostrar"
            class="absolute top-2 right-2 w-8 h-8 flex items-center justify-center rounded-lg text-gray-400 dark:text-slate-500 hover:text-gray-700 dark:hover:text-slate-200 hover:bg-gray-100 dark:hover:bg-white/[0.05] transition-colors duration-150 focus:outline-none focus-visible:ring-2 focus-visible:ring-emerald-500/50">
            <i class="fa-solid fa-xmark text-sm" aria-hidden="true"></i>
        </button>
        <p class="text-[13px] font-medium text-gray-900 dark:text-white">
            ¿Tu liga cobra inscripciones o arbitrajes y necesita facturar?
        </p>
        <p class="mt-1 text-[12px] text-gray-500 dark:text-slate-400">
            Hazlo con FACEC, facturación electrónica autorizada por el SRI.
        </p>
        <a :href="FACEC_URL" target="_blank" rel="noopener"
            class="mt-3 inline-flex items-center gap-1.5 min-h-[36px] px-3 rounded-lg text-[12px] font-semibold text-emerald-700 dark:text-emerald-400 border border-emerald-600/30 hover:bg-emerald-50 dark:hover:bg-emerald-500/10 transition-colors duration-150 focus:outline-none focus-visible:ring-2 focus-visible:ring-emerald-500/50">
            Conocer FACEC
            <i class="fa-solid fa-arrow-up-right-from-square text-[10px]" aria-hidden="true"></i>
        </a>
    </aside>
</template>
