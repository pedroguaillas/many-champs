@props(['url'])
<tr>
<td class="header">
<a href="{{ $url }}" style="display: inline-block;">
{{-- Logo MiLiga en PNG: Gmail y Outlook no muestran SVG. Usa APP_URL para la URL absoluta. --}}
<img src="{{ asset('images/brand/miliga-logo-fondo-claro.png') }}" alt="MiLiga" width="107" height="40" style="display: block; width: 107px; height: 40px; max-width: 107px; border: 0;">
</a>
</td>
</tr>
