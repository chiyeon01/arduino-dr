//단순연결리스트로 스택 구현
#include <stdio.h>
#include <stdlib.h>

typedef char element;

typedef struct Node{
    element data;
    struct Node* next;
}Node;

typedef struct{
    Node* top;
}StackType;

void init(StackType* S){
    S->top = NULL;
}

int isEmpty(StackType* S){
    return S->top == NULL;
}

Node* makeNode(element e){
    Node* node = (Node*)malloc(sizeof(Node));
    node->data = e;
    node->next = NULL;
    return node;
}

void push(StackType* S, element e){
    Node* node = makeNode(e);
    
    node->next = S->top;
    S->top = node;
}

element pop(StackType* S){
    if(isEmpty(S)){
        printf("Empty.\n");
        return -1;
    }
    
    Node* p = S->top;
    element e = p->data;
    
    S->top = p->next;
    free(p);
    
    return e;
}

element peek(StackType* S){
    if(isEmpty(S)){
        printf("Empty.\n");
        return -1;
    }
    
    return S->top->data;
}

void print(StackType* S){
    Node* p = S->top;
    
    while(p != NULL){
        printf("|  %c  |\n", p->data);
        printf(" ----- \n");
        p = p->next;
    }
    printf("\n");
}

int main(){
    
    StackType S;
    init(&S);
    
    push(&S, 'A');
    push(&S, 'B');
    push(&S, 'C'); print(&S);
    
    printf("Pop [%c]\n", pop(&S)); print(&S);
    printf("Peek [%c]\n", peek(&S)); print(&S);
    
    return 0;
}
