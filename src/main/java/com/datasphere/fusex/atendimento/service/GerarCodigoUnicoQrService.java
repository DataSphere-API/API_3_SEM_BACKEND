package com.datasphere.fusex.atendimento.service;

import com.datasphere.fusex.guiaproc.GuiaProcRepository;
import org.springframework.stereotype.Service;

import java.security.SecureRandom;

@Service
public class GerarCodigoUnicoQrService {

    private static final int TENTATIVAS = 200;

    private final SecureRandom sorteio = new SecureRandom();
    private final GuiaProcRepository guiaProcRepository;

    public GerarCodigoUnicoQrService(GuiaProcRepository guiaProcRepository) {
        this.guiaProcRepository = guiaProcRepository;
    }

    // Código de 4 dígitos (1000 a 9999), fácil de digitar na baixa da OCS.
    public String gerarCodigoUnicoQr() {
        for (int i = 0; i < TENTATIVAS; i++) {
            String codigo = String.valueOf(1000 + sorteio.nextInt(9000));
            if (guiaProcRepository.findByQr(codigo) == null) {
                return codigo;
            }
        }
        throw new IllegalStateException("Não há mais códigos de QR livres com 4 dígitos.");
    }
}