package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.theme.Amber

/** Blokada transakcji: zakupy wstrzymane, dopóki pracownik nie odblokuje kasy (PIN albo panel). */
@Composable
fun LockOverlay(vm: KasaViewModel) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Color(0xEE101816))
            .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null) {},
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Text("⏸", fontSize = 84.sp)
            Text("Transakcja wstrzymana", style = MaterialTheme.typography.displayMedium, color = Color.White)
            Text(vm.lockReason, style = MaterialTheme.typography.headlineSmall, color = Amber, textAlign = TextAlign.Center)
            Text("Poczekaj na obsługę — pracownik zaraz podejdzie.", style = MaterialTheme.typography.titleLarge, color = Color.White)
            Button(
                onClick = { vm.requestStaff(StaffAction.Unlock) },
                colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = Color.Black),
                modifier = Modifier
                    .padding(top = 12.dp)
                    .width(320.dp)
                    .height(64.dp),
            ) { Text("Odblokuj (obsługa)", fontSize = 20.sp) }
        }
    }
}

/** Tryb awarii: kasa informuje, że jest nieczynna. */
@Composable
fun OutOfOrderScreen(vm: KasaViewModel) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Color(0xFF263238)),
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text("🚧", fontSize = 96.sp)
            Text("Kasa chwilowo nieczynna", style = MaterialTheme.typography.displayMedium, color = Color.White)
            Text(
                vm.settings.outOfOrderMessage.ifBlank { "Przepraszamy za utrudnienia." },
                style = MaterialTheme.typography.headlineSmall,
                color = Amber,
                textAlign = TextAlign.Center,
            )
            Text("Zapraszamy do innej kasy lub do obsługi.", style = MaterialTheme.typography.titleLarge, color = Color.White)
        }
        Text(
            DefaultCatalog.STORE_NAME,
            color = Color.White.copy(alpha = 0.6f),
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(24.dp),
        )
        TextButton(
            onClick = { vm.requestStaff(StaffAction.EndOutOfOrder) },
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(16.dp),
        ) { Text("Obsługa", color = Color.White.copy(alpha = 0.6f)) }
    }
}
