"""ViT backbone + CORAL ordinal head — VGI exp_a/src/cdt/model.py 의 추론 부분과 같은 구조.

학습 체크포인트(best.pt 의 "model" state_dict)를 그대로 불러오려면 모듈 이름이 같아야 한다.
"""
from __future__ import annotations

import timm
import torch
import torch.nn as nn


class CoralHead(nn.Module):
    def __init__(self, in_dim: int, num_classes: int):
        super().__init__()
        self.fc = nn.Linear(in_dim, 1, bias=False)
        self.bias = nn.Parameter(torch.arange(num_classes - 1, 0, -1).float() / (num_classes - 1))

    def forward(self, h):
        return self.fc(h) + self.bias


class CDTModel(nn.Module):
    def __init__(self, backbone: str, num_classes: int = 6, img_size: int = 224):
        super().__init__()
        extra = {"img_size": img_size} if backbone.startswith(("vit", "deit")) else {}
        # pretrained=False: 가중치는 체크포인트에서 불러온다 (서버에서 HF 다운로드 없음).
        self.backbone = timm.create_model(backbone, pretrained=False, num_classes=0, **extra)
        self.head = CoralHead(self.backbone.num_features, num_classes)

    def forward(self, x):
        return {"logits": self.head(self.backbone(x))}

    @staticmethod
    @torch.no_grad()
    def class_probs(logits):
        """CORAL logits → 0..K-1 클래스 확률 (exp_a CDTModel.predict 와 같은 계산)."""
        p_gt = torch.sigmoid(logits.float())
        ones, zeros = torch.ones_like(p_gt[:, :1]), torch.zeros_like(p_gt[:, :1])
        cum = torch.cat([ones, p_gt, zeros], 1)
        probs = (cum[:, :-1] - cum[:, 1:]).clamp_min(0)
        return probs / probs.sum(1, keepdim=True).clamp_min(1e-8)
