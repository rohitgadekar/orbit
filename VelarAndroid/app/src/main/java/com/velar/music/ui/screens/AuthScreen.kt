package com.velar.music.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.data.AuthRepository
import com.velar.music.ui.theme.VelarColors
import kotlinx.coroutines.launch

@Composable
fun AuthScreen(
    authRepository: AuthRepository,
    onAuthenticated: () -> Unit
) {
    val scope = rememberCoroutineScope()
    val isLoading by authRepository.isLoading.collectAsState()
    val serverError by authRepository.errorMessage.collectAsState()

    var isSignUp by remember { mutableStateOf(false) }
    var displayName by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var inviteCode by remember { mutableStateOf("") }
    var passwordVisible by remember { mutableStateOf(false) }
    var feedbackMessage by remember { mutableStateOf<String?>(null) }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(
                    listOf(
                        Color(0xFF141822),
                        VelarColors.Obsidian,
                        VelarColors.Obsidian
                    )
                )
            )
            .statusBarsPadding()
            .imePadding()
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp, vertical = 32.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Spacer(modifier = Modifier.height(24.dp))

            // Emblem
            Box(
                modifier = Modifier
                    .size(72.dp)
                    .clip(CircleShape)
                    .background(
                        Brush.linearGradient(
                            listOf(Color.White.copy(alpha = 0.12f), Color.White.copy(alpha = 0.03f))
                        )
                    )
                    .border(1.dp, Color.White.copy(alpha = 0.16f), CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Rounded.GraphicEq,
                    contentDescription = "Velar",
                    tint = VelarColors.LunarWhite,
                    modifier = Modifier.size(34.dp)
                )
            }

            Spacer(modifier = Modifier.height(16.dp))

            Text(
                text = "V E L A R",
                color = VelarColors.LunarWhite,
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                letterSpacing = 6.sp
            )

            Spacer(modifier = Modifier.height(6.dp))

            Text(
                text = "24-Bit Hi-Res FLAC • Invite Only",
                color = VelarColors.Muted,
                fontSize = 13.sp,
                textAlign = TextAlign.Center
            )

            Spacer(modifier = Modifier.height(28.dp))

            // Mode switcher
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(VelarColors.Surface)
                    .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(14.dp))
                    .padding(4.dp)
            ) {
                listOf(false to "Sign In", true to "Invite Sign Up").forEach { (signUpTab, label) ->
                    val selected = isSignUp == signUpTab
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (selected) VelarColors.Elevated else Color.Transparent)
                            .clickable {
                                isSignUp = signUpTab
                                feedbackMessage = null
                            }
                            .padding(vertical = 10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = label,
                            color = if (selected) VelarColors.LunarWhite else VelarColors.Muted,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(20.dp))

            if (!authRepository.isConfigured) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFF2B1C14))
                        .border(0.75.dp, Color(0xFFF59E0B).copy(alpha = 0.4f), RoundedCornerShape(12.dp))
                        .padding(12.dp)
                ) {
                    Text(
                        text = "Configure SUPABASE_URL and SUPABASE_ANON_KEY in VelarAndroid/secrets.properties before signing in.",
                        color = Color(0xFFFDE68A),
                        fontSize = 12.sp
                    )
                }
                Spacer(modifier = Modifier.height(14.dp))
            }

            if (isSignUp) {
                VelarTextField(
                    value = displayName,
                    onValueChange = { displayName = it },
                    label = "Display Name",
                    placeholder = "Rohit",
                    keyboardType = KeyboardType.Text
                )
                Spacer(modifier = Modifier.height(12.dp))
            }

            VelarTextField(
                value = email,
                onValueChange = { email = it },
                label = "Email",
                placeholder = "you@velar.audio",
                keyboardType = KeyboardType.Email
            )

            Spacer(modifier = Modifier.height(12.dp))

            OutlinedTextField(
                value = password,
                onValueChange = { password = it },
                label = { Text("Password", color = VelarColors.Muted) },
                placeholder = { Text("••••••••", color = VelarColors.Muted.copy(alpha = 0.5f)) },
                singleLine = true,
                visualTransformation = if (passwordVisible) VisualTransformation.None else PasswordVisualTransformation(),
                trailingIcon = {
                    IconButton(onClick = { passwordVisible = !passwordVisible }) {
                        Icon(
                            imageVector = if (passwordVisible) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                            contentDescription = "Toggle password",
                            tint = VelarColors.Muted
                        )
                    }
                },
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Password,
                    imeAction = if (isSignUp) ImeAction.Next else ImeAction.Done
                ),
                colors = velarInputColors(),
                shape = RoundedCornerShape(14.dp),
                modifier = Modifier.fillMaxWidth()
            )

            if (isSignUp) {
                Spacer(modifier = Modifier.height(12.dp))
                VelarTextField(
                    value = inviteCode,
                    onValueChange = { inviteCode = it },
                    label = "Invite Code",
                    placeholder = "VELAR-XXXX",
                    keyboardType = KeyboardType.Text,
                    imeAction = ImeAction.Done
                )
            }

            val errorToShow = feedbackMessage ?: serverError
            if (!errorToShow.isNullOrBlank()) {
                Spacer(modifier = Modifier.height(12.dp))
                Text(
                    text = errorToShow,
                    color = if (errorToShow.contains("Check your email", ignoreCase = true)) {
                        VelarColors.AccentBlue
                    } else {
                        VelarColors.LovedRed
                    },
                    fontSize = 13.sp,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth()
                )
            }

            Spacer(modifier = Modifier.height(22.dp))

            Button(
                onClick = {
                    feedbackMessage = null
                    scope.launch {
                        if (isSignUp) {
                            val (ok, msg) = authRepository.signUp(displayName, email, password, inviteCode)
                            if (ok && authRepository.session.value != null) {
                                onAuthenticated()
                            } else {
                                feedbackMessage = msg
                            }
                        } else {
                            val ok = authRepository.signIn(email, password)
                            if (ok) {
                                onAuthenticated()
                            }
                        }
                    }
                },
                enabled = !isLoading && email.isNotBlank() && password.isNotBlank() && (!isSignUp || inviteCode.isNotBlank()),
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = VelarColors.LunarWhite,
                    contentColor = VelarColors.Obsidian,
                    disabledContainerColor = Color.White.copy(alpha = 0.25f),
                    disabledContentColor = VelarColors.Obsidian.copy(alpha = 0.6f)
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(52.dp)
            ) {
                if (isLoading) {
                    CircularProgressIndicator(
                        color = VelarColors.Obsidian,
                        strokeWidth = 2.dp,
                        modifier = Modifier.size(20.dp)
                    )
                } else {
                    Text(
                        text = if (isSignUp) "Redeem Invite & Join" else "Sign In",
                        fontSize = 15.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
            }
        }
    }
}

@Composable
private fun VelarTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    placeholder: String,
    keyboardType: KeyboardType,
    imeAction: ImeAction = ImeAction.Next
) {
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        label = { Text(label, color = VelarColors.Muted) },
        placeholder = { Text(placeholder, color = VelarColors.Muted.copy(alpha = 0.5f)) },
        singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = keyboardType, imeAction = imeAction),
        colors = velarInputColors(),
        shape = RoundedCornerShape(14.dp),
        modifier = Modifier.fillMaxWidth()
    )
}

@Composable
private fun velarInputColors() = OutlinedTextFieldDefaults.colors(
    focusedTextColor = VelarColors.LunarWhite,
    unfocusedTextColor = VelarColors.LunarWhite,
    focusedContainerColor = VelarColors.InputBackground,
    unfocusedContainerColor = VelarColors.InputBackground,
    focusedBorderColor = VelarColors.Titanium,
    unfocusedBorderColor = VelarColors.SubtleBorder,
    cursorColor = VelarColors.LunarWhite
)
