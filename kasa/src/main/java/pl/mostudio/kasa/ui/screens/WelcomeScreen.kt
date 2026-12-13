package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.theme.Teal
import pl.mostudio.kasa.ui.theme.TealDark

@Composable
fun WelcomeScreen(vm: KasaViewModel) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Brush.linearGradient(listOf(Teal, TealDark)))
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                onClick = vm::start,
            ),
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text("🛒", fontSize = 96.sp)
            Text("Witaj!", style = MaterialTheme.typography.displayMedium, color = Color.White)
            Text(
                "Dotknij ekranu, aby rozpocząć zakupy",
                style = MaterialTheme.typography.headlineSmall,
                color = Color.White.copy(alpha = 0.9f),
            )
            Row(
                horizontalArrangement = Arrangement.spacedBy(20.dp),
                modifier = Modifier.padding(top = 24.dp),
            ) {
                Button(
                    onClick = vm::start,
                    shape = RoundedCornerShape(20.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = TealDark),
                    modifier = Modifier
                        .width(320.dp)
                        .height(84.dp),
                ) { Text("Rozpocznij", fontSize = 26.sp, fontWeight = FontWeight.Bold) }
                OutlinedButton(
                    onClick = vm::openLoyalty,
                    shape = RoundedCornerShape(20.dp),
                    border = BorderStroke(2.dp, Color.White),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = Color.White),
                    modifier = Modifier
                        .width(320.dp)
                        .height(84.dp),
                ) { Text("💚 Mam kartę klienta", fontSize = 22.sp) }
            }
            OutlinedButton(
                onClick = {
                    vm.start()
                    vm.selectTab(ShopTab.Deposit)
                },
                shape = RoundedCornerShape(20.dp),
                border = BorderStroke(2.dp, Color.White.copy(alpha = 0.7f)),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = Color.White),
                modifier = Modifier
                    .width(660.dp)
                    .height(64.dp),
            ) { Text("♻️ Oddaj butelki i puszki (kaucja)", fontSize = 20.sp) }
            Text(
                "Skanuj kamerą albo wpisuj kody · kupony i karta klienta · płatność kartą, BLIK lub telefonem",
                color = Color.White.copy(alpha = 0.8f),
                modifier = Modifier.padding(top = 24.dp),
            )
        }
        if (vm.settings.demoMode) {
            Text(
                "🧪 TRYB DEMO",
                color = Color.Black,
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(20.dp)
                    .background(Amber, RoundedCornerShape(50))
                    .padding(horizontal = 16.dp, vertical = 8.dp),
            )
        }
        Column(
            Modifier
                .align(Alignment.BottomCenter)
                .padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(
                when {
                    vm.panelError != null -> "⚠️ " + vm.panelError
                    vm.panelAddress != null -> "💻 Panel sklepu na laptopie: " + vm.panelAddress +
                        if (vm.panelsConnected > 0) "  ·  połączono (${vm.panelsConnected})" else ""
                    else -> "💻 Panel sklepu: połącz tablet z Wi-Fi"
                },
                color = Color.White,
                style = MaterialTheme.typography.titleMedium,
            )
            Text(DefaultCatalog.STORE_NAME + " · kasa samoobsługowa", color = Color.White.copy(alpha = 0.7f))
        }
    }
}
