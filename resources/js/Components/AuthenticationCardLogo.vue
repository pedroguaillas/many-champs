<script setup>
import { Link } from '@inertiajs/vue3';
</script>

<template>
    <Link :href="'/'" aria-label="MiLiga, ir al inicio"
        class="inline-flex items-center rounded-lg focus:outline-none focus-visible:ring-2 focus-visible:ring-emerald-500/50 focus-visible:ring-offset-4 focus-visible:ring-offset-slate-950">
        <!-- Páginas de acceso: siempre fondo oscuro -->
        <img src="/images/brand/miliga-logo-fondo-oscuro.svg" alt="MiLiga" width="107" height="40" class="h-10 w-auto" />
    </Link>
</template>
